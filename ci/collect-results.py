"""Merge per-job artifacts into the version branch or a disposable preview."""

import json
import os
import re
import shutil
import subprocess
import sys
from collections import OrderedDict
from datetime import datetime, timezone
from pathlib import Path
from tempfile import TemporaryDirectory
from urllib.error import HTTPError
from urllib.request import urlopen


ROOT = Path("results")
IPFS = Path("ipfs")
EPM = "/usr/bin/epm"


def copy_files(source, dest):
    for path in source.glob("*"):
        if not path.is_file() or path.is_symlink():
            sys.exit(f"Invalid artifact: {path}")
        if dest.name == "app-versions" and not path.read_bytes().strip():
            print(f"Skipping empty version: {path}", file=sys.stderr)
            continue
        dest.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(path, dest / path.name)


def merge_logs(source, dest, success, failure, error_dir):
    passed = {p.name for p in (source / success).glob("*.log")}
    failed = {p.name for p in (source / failure).glob("*.log")}
    if not passed and not failed:
        sys.exit(f"No test logs in {source}")
    if passed & failed:
        sys.exit(f"Conflicting results in {source}: {passed & failed}")
    copy_files(source / success, dest / "logs")
    copy_files(source / failure, dest / error_dir)
    for name in passed:
        (dest / error_dir / name).unlink(missing_ok=True)
    return {"passed": len(passed), "failed": len(failed)}


def verified_downloads():
    # Only current ALT jobs use IPFS exclusively. A different DEB or RPM
    # installed directly from upstream does not validate the cached file.
    verified = set()
    for hits in Path("epm-results").glob("ALTLinux-*/ipfs-hits/*"):
        if hits.is_symlink() or not hits.is_file():
            sys.exit(f"Invalid artifact: {hits}")
        app = hits.name
        if not (IPFS / "logs" / f"{app}-download.log").is_file():
            continue
        if not (hits.parents[1] / "epm-logs" / f"{app}.log").is_file():
            continue
        for line in hits.read_bytes().splitlines():
            url, _, cid = line.partition(b" ")
            if url and re.fullmatch(rb"Qm[1-9A-HJ-NP-Za-km-z]{44}", cid):
                verified.add((url, cid))
    return verified


def published_databases(series, directory):
    # The common index and the release index can be updated at different times.
    paths = []
    for prefix in ("", f"releases/{series}/"):
        url = f"https://eepm.ru/{prefix}app-versions/eget-ipfs-db.txt"
        path = Path(directory) / ("series" if prefix else "common")
        try:
            with urlopen(url, timeout=30) as response:
                if response.status != 200:
                    sys.exit(f"Unexpected HTTP {response.status} for {url}")
                path.write_bytes(response.read())
        except HTTPError as error:
            if prefix and error.code == 404:
                # The first export creates the directory for a new series.
                print(f"No published IPFS database for {series} yet")
                continue
            raise
        paths.append(path)
    return paths


def merge_downloads(published):
    dest = ROOT / "ipfs"
    counts = merge_logs(IPFS, dest, "logs", "errors", "errors")
    # eget searches backwards by URL and by CID. Keep historical mappings
    # and move only exact duplicates to their last occurrence.
    db = dest / "eget-ipfs-db.txt"
    entries = OrderedDict()
    verified = verified_downloads()
    skipped = 0
    # Older series also stored a separate p11 database. Import it only
    # on the first update so it cannot override newer results on each run.
    legacy = ROOT / "version/ALTLinux-p11" / db.name
    sources = [db] if db.exists() else []
    if legacy.exists() and not (ROOT / "meta/download.json").exists():
        sources.append(legacy)
        # The old GitLab snapshot predates the live indexes.
        sources.extend(published)
    else:
        # Keep new historical records, but don't roll back newer CI mappings.
        sources[:0] = published
    current = IPFS / db.name
    for path in [*sources, current]:
        found = False
        with path.open("rb") as stream:
            for line in stream:
                if not line.strip():
                    continue
                found = True
                record = line.rstrip(b"\r\n") + b"\n"
                url, _, rest = record.partition(b" ")
                cid, _, filename = rest.partition(b" ")
                if not filename.strip() or not re.fullmatch(rb"Qm[1-9A-HJ-NP-Za-km-z]{44}", cid):
                    if path == db or path in published:
                        sys.exit(f"Invalid record in IPFS database: {path}")
                    skipped += 1
                    continue
                if path == current and (url, cid) not in verified:
                    skipped += 1
                    continue
                entries[record] = url
                entries.move_to_end(record)
        if not found:
            sys.exit(f"Empty database: {path}")
    print(f"IPFS: skipped {skipped} unverified records")
    if entries:
        staging = db.with_suffix(".tmp")
        with staging.open("wb") as out:
            out.writelines(entries)
        staging.replace(db)
    return dict(counts, urls=len(set(entries.values())), records=len(entries), skipped=skipped)


def save_meta(name, stats):
    meta = ROOT / "meta"
    meta.mkdir(exist_ok=True)
    data = dict(timestamp=datetime.now(timezone.utc).isoformat(),
                pipeline_id=int(os.environ["CI_PIPELINE_ID"]),
                commit_sha=os.environ["CI_COMMIT_SHA"], stats=stats)
    (meta / f"{name}.json").write_text(json.dumps(data, indent=2, sort_keys=True) + "\n")


def main(mode, series=None):
    systems = {}
    for source in sorted(Path("epm-results").iterdir()):
        dest = ROOT / source.name
        systems[source.name] = merge_logs(source, dest, "epm-logs", "epm-errors", "epm-errors")
        for old, new in (("epm-files", "filelist"), ("epm-requires", "requires"),
                         ("epm-play-versions", "app-versions")):
            copy_files(source / old, dest / new)

    if not systems:
        sys.exit("No results to collect")
    if mode == "get-version":
        if not {"ALTLinux-p11", "ALTLinux-Sisyphus"} <= systems.keys():
            sys.exit("Missing p11 or Sisyphus results")
    elif mode == "full-test":
        for prefix in ("ALTLinux-Sisyphus", "Debian-", "Fedora-"):
            if not any(system.startswith(prefix) for system in systems):
                sys.exit(f"Missing results for {prefix}")
    elif mode != "custom":
        sys.exit(f"Unknown preset: {mode}")

    if "ALTLinux-p11" in systems:
        versions = ROOT / "ALTLinux-p11/app-versions"
        versions.mkdir(exist_ok=True)
        for name, args in (("eepm", ["--short", "--version"]),
                           ("epm-play-list.txt", ["play", "--full-list-all"])):
            content = subprocess.check_output([EPM, *args])
            if not content.strip():
                sys.exit(f"Empty EPM output for {name}")
            (versions / name).write_bytes(content)

    save_meta(mode, systems)
    if mode in ("get-version", "full-test") or IPFS.is_dir():
        with TemporaryDirectory(dir=".") as tmp:
            published = published_databases(series, tmp) if series else []
            save_meta("download", merge_downloads(published))
    if {"ALTLinux-p11", "ALTLinux-Sisyphus"} & systems.keys():
        subprocess.run([sys.executable, "ci/export-release.py", ROOT, "releases"], check=True)


if __name__ == "__main__":
    main(*sys.argv[1:])

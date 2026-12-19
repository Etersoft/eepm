"""Build a release preview from CI results. Never write into a published tree."""

import gzip
import json
import shutil
import subprocess
import sys
from datetime import datetime, timezone
from pathlib import Path


def export_p11(source, root, epm, version):
    versions = root / "app-versions"
    versions.mkdir()
    saved = source / "app-versions"
    for path in (saved / "epm-play-list.txt", source.parent / "ipfs/eget-ipfs-db.txt"):
        if path.is_file() and path.stat().st_size:
            shutil.copyfile(path, versions / path.name)
    if not (versions / "epm-play-list.txt").exists():
        with (versions / "epm-play-list.txt").open("wb") as out:
            subprocess.run([epm, "play", "--full-list-all"], stdout=out, check=True)

    with (versions / "epm-play-list-full.txt").open("wb") as table:
        for path in sorted(saved.glob("*")):
            if path.name == "epm-play-list.txt":
                continue
            fields = path.read_bytes().split()
            if not 1 <= len(fields) <= 2 or len(path.name.split()) != 1:
                print(f"Skipping invalid version: {path}", file=sys.stderr)
                continue
            shutil.copyfile(path, versions / path.name)
            table.write(path.name.encode() + b" " + b" ".join(fields) + b"\n")
        if not (versions / "eepm").exists():
            (versions / "eepm").write_text(version + "\n")
            table.write(b"eepm " + version.encode() + b"\n")

    for log in sorted((source / "logs").glob("*.log")):
        shutil.copyfile(log, root / "logs" / log.stem)

    requires = set()
    with (versions / "epm-play-requires_index.txt").open("wb") as index:
        for item, app in export_metadata(source / "requires", root / "requires"):
            requires.add(item)
            index.write(item + b"\t" + app + b"\n")
    with (versions / "epm-play-requires.txt").open("wb") as out:
        for item in sorted(requires):
            out.write(item + b"\n")

    with gzip.GzipFile(versions / "epm-play-content_index.txt.gz", "wb", mtime=0) as index:
        for item, app in export_metadata(source / "filelist", root / "filelist"):
            index.write(item + b"\t" + app + b"\n")


def export_metadata(source, dest):
    for path in sorted(source.glob("*")):
        app = path.name
        invalid = False
        with path.open("rb") as src, (dest / app).open("wb") as out:
            for line in src:
                item = line.rstrip(b"\r\n")
                # Legacy jobs mixed rpm/apt diagnostics into stdout.
                if not item or item.startswith((b" # ", b" $ ")):
                    continue
                if item.startswith((b"WARNING:", b"W:", b"E:", b"ERROR:")) or (
                    dest.name == "filelist" and not item.startswith(b"/")
                ):
                    invalid = True
                    continue
                out.write(item + b"\n")
                yield item, app.encode()
        if invalid and not (dest / app).stat().st_size:
            (dest / app).unlink()


def export_errors(source, root, branch):
    # The existing dashboards own their HTML, history and bug associations.
    report = root / "epm-errors" / "ci" / branch
    (report / "logs").mkdir(parents=True)
    rows = []
    for path in sorted((source / "epm-errors").glob("*.log")):
        shutil.copyfile(path, report / "logs" / path.name)
        cause = ""
        with path.open(errors="replace") as stream:
            for line in stream:
                if line.startswith(("ERROR:", "FATAL:")):
                    cause = line.strip()
                    break
        rows.append(dict(app=path.stem, host="ci", category="other",
                         cause=cause, log="logs/" + path.name))
    data = dict(generated=datetime.now(timezone.utc).isoformat(),
                source=dict(id="ci", branch=branch, distro="ALTLinux"), rows=rows)
    (report / "data.json").write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n")


def main(source, output):
    epm = Path("/usr/bin/epm")
    p11 = source / "ALTLinux-p11"
    sisyphus = source / "ALTLinux-Sisyphus"
    if not p11.is_dir() and not sisyphus.is_dir():
        sys.exit(f"No ALT p11 or Sisyphus results in {source}")
    saved_version = p11 / "app-versions" / "eepm"
    if saved_version.is_file():
        version = saved_version.read_text().strip()
    else:
        version = subprocess.check_output([epm, "--short", "--version"], text=True).strip()
    major, minor, _ = version.split(".", 2)
    if not major.isdigit() or not minor.isdigit():
        sys.exit(f"Invalid eepm version: {version}")
    root = output / f"{major}.{minor}"
    root.mkdir(parents=True)
    if p11.is_dir():
        for name in ("logs", "filelist", "requires"):
            (root / name).mkdir()
        export_p11(p11, root, epm, version)
        export_errors(p11, root, "p11")
    if sisyphus.is_dir():
        export_errors(sisyphus, root, "sisyphus")


if __name__ == "__main__":
    main(Path(sys.argv[1]), Path(sys.argv[2]))

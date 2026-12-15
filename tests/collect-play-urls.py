#!/usr/bin/env python3
"""List direct package URLs in play.d without running installers.

On epm-update, set EGET_IPFS_API as in ~/bin/run-test-keep-ipfs-db.sh.
Run tests/collect-play-urls.py --add [code telegram ...] to populate the
local database. Each run retries previously failed URLs still in scope first.
Use --failures PATH if the database directory is read-only. Publishing the
database is a separate step. Dynamic listings, arbitrary
shell expressions and ipfs:// links are outside the scope of this pass.
"""
import argparse
import fcntl
import hashlib
import os
from pathlib import Path
import re
from string import Template
import subprocess
import sys
import tempfile


def package_urls(path):
    # Only expand known literals. Never source play scripts, even with
    # --print-url, as some install prerequisites before printing the URL.
    text = '\n'.join(line for line in path.read_text().splitlines()
                     if not line.lstrip().startswith('#'))
    versions = re.findall(r"""\bVERSION=["']?(\d[\d._]+)(?=["'\s;]|$)""", text)
    constants = dict(re.findall(r'^([A-Z]+)="(https?://[^"$ ]+)"', text, re.M))
    constants.pop('PKGURL', None)
    constants['PKGNAME'] = path.stem
    # Ignore assignments immediately replaced with an explicit IPFS link.
    text = re.sub(r'(?m)^ *PKGURL=.*\n(?= *PKGURL="ipfs://)', '', text)
    templates = re.findall(r"""(?:^|\)\s+)\s*PKGURL=["']?([^"'\n;]+)""", text, re.M)
    app = path.stem
    if app == 'saby':
        templates.extend(re.findall(r'"(\$DLBASE/[^"]+)"', text))
    for version in versions or ['']:
        values = dict(constants)
        if version:
            values['VERSION'] = version
        variants = [{}]
        # Expand the compatibility branches even on a modern build host.
        if app == 'code':
            variants = [dict(pkgtype=p, arch=a) for p in ('rpm', 'deb')
                        for a in ('x64', 'arm64', 'armhf')]
        elif app == 'telegram':
            base = constants['URL'] + '/releases/download/v' + version
            variants = [dict(PKGBASEURL=base, filename=f'tsetup.{version}.tar.xz')]
        elif app == 'onlyoffice':
            variants = [dict(file='onlyoffice-desktopeditors_amd64.deb')]
        elif app == 'zoom':
            variants = [dict(arch='i686', pkgtype='rpm'), dict(arch='i386', pkgtype='deb')]
        elif app in ('thinlinc-client', 'sane-panakvs'):
            names = re.findall(r'^\s*file="([^"]+)"', text, re.M)
            if app == 'thinlinc-client':
                releases = dict(re.findall(r'(\d+\.\d+\.\d+)\) RELEASE="(\d+)"', text))
                if version not in releases:
                    continue
                values['VERSION'] += '-' + releases[version]
                armhf = versions[0]
                names = [name for name in names
                         if ('armhf' in name or 'armv7hl' in name) == (version == armhf)]
            variants = [dict(file=Template(name).safe_substitute(values)) for name in names]
        elif app == 'gitlab-runner':
            variants = [dict(pkg=p, arch='amd64') for p in ('rpm', 'deb')]
        elif app == 'realvnc-server':
            variants = [dict(mask=Template(mask).safe_substitute(values))
                        for mask in re.findall(r'^\s*mask="([^"]+)"', text, re.M)]
        elif app == 'forticlient':
            variants = [dict(arch='amd64')]
        elif app in ('killo', 'rustdesk-libsciter-gtk'):
            variants = [dict(ARCH=a, arch=a) for a in ('x64', 'arm64')]
        elif app == 'voicekey':
            variants = [dict(variant=a) for a in ('x86_64', 'aarch64')]
        for template in templates:
            if app == 'code' and '$VERSION' not in template:
                continue
            if '$(' in template or '`' in template:
                continue
            for variant in variants:
                for url in Template(template).safe_substitute(values, **variant).split():
                    if re.fullmatch(r"""https?://[^\s$*'"<>|\\{}\[\]]+""", url):
                        yield url


def checked_download(url, digest, work):
    # For HTTP, verify the checksum from the play script before pinning.
    name = url.rsplit('/', 1)[-1]
    if not re.fullmatch(r'[a-zA-Z0-9_-]+[.]zip', name):
        raise ValueError('invalid archive name')
    subprocess.run(['wget', '--timeout=25', '--tries=2', '-O', name, url],
                   cwd=work, timeout=300, check=True)
    checksum = hashlib.sha256()
    with (Path(work) / name).open('rb') as src:
        for block in iter(lambda: src.read(1048576), b''):
            checksum.update(block)
    if checksum.hexdigest() != digest:
        raise ValueError('SHA-256 mismatch')
    cid = subprocess.check_output(['ipfs', '--api', os.environ['EGET_IPFS_API'],
                                   'add', '-Q', '--cid-version=0', name],
                                  cwd=work, timeout=900, text=True).strip()
    return url, cid, name


def add_url(url, db, tmp, digest=None):
    if url.startswith('https://disk.yandex.ru/'):
        raise ValueError('Yandex Disk share requires a download link')
    if not digest and not url.startswith('https://'):
        raise ValueError('HTTP requires separate checksum verification')
    with tempfile.TemporaryDirectory(dir=tmp) as work:
        # Stage the row so a failed download never changes the main database.
        stage = Path(work) / 'db'
        stage.touch()
        if digest:
            real, cid, name = checked_download(url, digest, work)
        else:
            env = dict(os.environ, EGET_IPFS='local', EGET_IPFS_DB=str(stage))
            if url.startswith('https://wdl1.pcfg.cache.wpscdn.com/'):
                env['EGET_BACKEND'] = 'wget'
            subprocess.run(['epm', 'tool', 'eget', url], env=env, cwd=work,
                           timeout=900, check=True)
            real, cid, name = stage.read_text().split()
        if not re.fullmatch(r'Qm[1-9A-HJ-NP-Za-km-z]{44}', cid) or '/' in name or name in ('.', '..'):
            raise ValueError('invalid IPFS record')
        package = Path(work) / name
        if not package.is_file() or name == stage.name or not package.stat().st_size:
            raise ValueError('missing or empty package')
        with package.open('rb') as stream:
            prefix = stream.read(1024).lower()
            if b'<html' in prefix or b'<!doctype html' in prefix:
                raise ValueError('downloaded an HTML page')
        if real != url and (not real.startswith('https://') or '?' in real):
            raise ValueError('unexpected redirect')
        with db.open('a+') as out:
            fcntl.flock(out, fcntl.LOCK_EX)
            out.seek(0)
            known = {line.split()[0] for line in out if line.strip()}
            if url in known:
                return
            # Keep the original URL too, for unavailable redirect servers.
            for key in dict.fromkeys((real, url)):
                if key not in known:
                    print(key, cid, name, file=out)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('apps', nargs='*', help='play script names (default all)')
    parser.add_argument('--add', action='store_true', help='add missing URLs to IPFS')
    parser.add_argument('--failures', type=Path, help='pending URLs (default <db>.failed)')
    parser.add_argument('--db', type=Path, default=Path('/var/lib/eepm/eget-ipfs-db.txt'))
    play = Path(__file__).resolve().parents[1] / 'play.d'
    parser.add_argument('--play-dir', type=Path, default=play if play.is_dir() else Path('/etc/eepm/play.d'))
    args = parser.parse_args()
    scripts = {p.stem: p for p in sorted(args.play_dir.glob('*.sh'))}
    if not scripts or set(args.apps) - scripts.keys():
        parser.error('missing play directory or unknown app')
    urls = dict.fromkeys(url for app in args.apps or scripts for url in package_urls(scripts[app]))
    if not args.add:
        for url in urls:
            print(url)
        return 0
    tmp = os.getenv('TMPDIR')
    if not tmp or not os.path.isdir(tmp) or not os.access(tmp, os.W_OK):
        parser.error('a writable TMPDIR is required')
    if not os.getenv('EGET_IPFS_API') or not os.access(args.db, os.W_OK):
        parser.error('set EGET_IPFS_API and specify an existing writable database')
    data = args.db.read_text()
    if data and not data.endswith('\n'):
        parser.error('incomplete last database record')
    known = {line.split()[0] for line in data.splitlines() if line.strip()}
    checksums = {}
    if 'spravki-bk' in scripts:
        checksums = dict(re.findall(
            r'^ +PKGURL="(http://[^"]+)"\s+spravki_bk_checksum="sha256:([a-f0-9]{64})"',
            scripts['spravki-bk'].read_text(), re.M))
    pending = args.failures or Path(str(args.db) + '.failed')
    if pending.resolve() == args.db.resolve() or (pending.exists() and pending.samefile(args.db)):
        parser.error('failure list must be separate from the IPFS database')
    if not pending.parent.is_dir() or not os.access(pending.parent, os.W_OK):
        parser.error('failure list needs a writable directory')
    # Only retry addresses still in play.d. Never execute URLs from the log.
    previous = set(pending.read_text().splitlines()) if pending.exists() else set()
    added = 0
    failures = set()
    for url in sorted(urls, key=lambda u: u not in previous):
        if url in known:
            continue
        try:
            add_url(url, args.db, os.path.abspath(tmp), checksums.get(url))
            added += 1
        except (ValueError, OSError, subprocess.SubprocessError) as error:
            print(f'{url}: {error}', file=sys.stderr)
            failures.add(url)
    failed = len(failures)
    # A targeted run must preserve failures belonging to other applications.
    with pending.open('a+') as out:
        fcntl.flock(out, fcntl.LOCK_EX)
        out.seek(0)
        if args.apps:
            failures.update(set(out.read().splitlines()) - urls.keys())
        out.seek(0)
        out.truncate()
        out.writelines(url + '\n' for url in sorted(failures))
    print(f'{len(urls)} URLs, {added} added, {failed} failed', file=sys.stderr)
    return int(bool(failed))


if __name__ == '__main__':
    sys.exit(main())

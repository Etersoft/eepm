#!/bin/sh

TAR="$1"
RETURNTARNAME="$2"
VERSION="$3"

PRODUCT=gigacode-desktop
PRODUCTDIR=opt/$PRODUCT

. "$(dirname "$0")/common.sh"

[ -n "$VERSION" ] || VERSION="$(basename "$TAR" | sed -n 's/^gigacode-desktop-linux-\([0-9.]*\)\.zip$/\1/p')"
[ -n "$VERSION" ] || fatal "Can't get GigaCode Desktop version"

mkdir -p "$PRODUCTDIR" usr/share/applications || fatal
erc -C "$PRODUCTDIR" unpack "$TAR" || fatal
[ -f "$PRODUCTDIR/gigacode" ] || fatal "GigaCode Desktop executable not found"
chmod 755 "$PRODUCTDIR/gigacode" || fatal

epm assure python3 || fatal "python3 is required to prepare GigaCode Desktop"

asar_dir=.gigacode-asar
a='' python3 - "$PRODUCTDIR/resources/app.asar" "$asar_dir" <<'EOF_ICON' || fatal "Can't extract GigaCode Desktop icons"
import json
from pathlib import Path
import struct
import sys

with open(sys.argv[1], 'rb') as archive:
    _, header_size, _, json_size = struct.unpack('<4I', archive.read(16))
    files = json.loads(archive.read(json_size))['files']
    icons = files['dist']['files']['app-icons']['files']
    for size in (16, 24, 32, 48, 64, 96, 128, 256, 512):
        icon = icons[f'icon-{size}.png']
        archive.seek(8 + header_size + int(icon['offset']))
        data = archive.read(icon['size'])
        if len(data) != icon['size'] or data[:8] != b'\x89PNG\r\n\x1a\n':
            raise ValueError(f'Invalid {size}px PNG in GigaCode ASAR')
        target = Path(sys.argv[2]) / 'dist' / 'app-icons' / f'icon-{size}.png'
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(data)
EOF_ICON
for size in 16 24 32 48 64 96 128 256 512; do
    install -Dm644 "$asar_dir/dist/app-icons/icon-$size.png" \
        "usr/share/icons/hicolor/${size}x${size}/apps/$PRODUCT.png" || fatal
done

# Upstream registration writes a second desktop entry without an icon.
mkdir -p usr/bin || fatal
cat >"usr/bin/$PRODUCT" <<EOF_LAUNCHER
#!/bin/sh
GIGACODE_SKIP_PROTOCOL_REGISTRATION=1 exec /$PRODUCTDIR/gigacode "\$@"
EOF_LAUNCHER
chmod 755 "usr/bin/$PRODUCT" || fatal

cat >usr/share/applications/gigacode.desktop <<EOF_DESKTOP
[Desktop Entry]
Type=Application
Name=GigaCode Desktop
Exec=$PRODUCT %u
Icon=$PRODUCT
Terminal=false
Categories=Development;Office;
MimeType=x-scheme-handler/gigacode;
StartupNotify=true
StartupWMClass=gigacode
EOF_DESKTOP

PKGNAME=$PRODUCT-$VERSION
erc pack "$PKGNAME.tar" opt usr || fatal

cat >"$PKGNAME.tar.eepm.yaml" <<EOF_META
name: $PRODUCT
version: $VERSION
group: Development/Tools
license: Proprietary
url: https://gigacode.ru/
summary: GigaCode Desktop
EOF_META

return_tar "$PKGNAME.tar"

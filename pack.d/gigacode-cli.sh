#!/bin/sh

TAR="$1"
RETURNTARNAME="$2"
VERSION="$3"

PRODUCT=gigacode-cli
PRODUCTDIR=opt/$PRODUCT

. "$(dirname "$0")/common.sh"

[ -n "$VERSION" ] || VERSION="$(basename "$TAR" | sed -n 's/^gigacode-cli-linux-\([0-9.]*\)\.tar\.gz$/\1/p')"
[ -n "$VERSION" ] || fatal "Can't get GigaCode CLI version"

mkdir -p unpacked "$PRODUCTDIR" usr/bin || fatal
erc -C unpacked unpack "$TAR" || fatal
# erc -C unwraps the archive's single top-level gigacode directory.
payload=unpacked
launcher="$payload/bin/gigacode"
[ -f "$launcher" ] || fatal "GigaCode CLI launcher not found"
[ -f "$payload/lib/cli-entry.js" ] || fatal "GigaCode CLI entry point not found"
[ -f "$payload/runtime/node/bin/node" ] || fatal "Bundled Node runtime not found"
rg="$payload/lib/vendor/ripgrep/x64-linux/rg"
[ -f "$rg" ] || fatal "Bundled ripgrep not found"
[ -z "$(find "$payload" -type l -print -quit)" ] || fatal "Unexpected symbolic link in GigaCode CLI payload"
chmod 755 "$launcher" "$payload/runtime/node/bin/node" "$rg" || fatal
cp -a "$payload/." "$PRODUCTDIR/" || fatal

cat >usr/bin/gigacode <<EOF_SH
#!/bin/sh
exec /$PRODUCTDIR/bin/gigacode "\$@"
EOF_SH
chmod 755 usr/bin/gigacode || fatal

PKGNAME=$PRODUCT-$VERSION
erc pack "$PKGNAME.tar" opt usr || fatal

cat >"$PKGNAME.tar.eepm.yaml" <<EOF_META
name: $PRODUCT
version: $VERSION
group: Development/Tools
license: Proprietary
url: https://gigacode.ru/
summary: GigaCode CLI
EOF_META

return_tar "$PKGNAME.tar"

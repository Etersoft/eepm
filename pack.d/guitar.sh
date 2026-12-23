#!/bin/sh

TAR="$1"
RETURNTARNAME="$2"

. "$(dirname "$0")/common.sh"

VERSION="$(basename "$TAR" -x86_64.AppImage)"
VERSION="${VERSION#Guitar-}"
PKGNAME="$PRODUCT-$VERSION"

erc --here -C image unpack "$TAR" || fatal

# Guitar's RUNPATH is $ORIGIN/../lib. Keep libsodium private and use system Qt.
mkdir -p opt/guitar/bin opt/guitar/lib usr/share/doc || fatal
mv image/usr/bin/Guitar opt/guitar/bin/ || fatal
mv image/usr/lib/soramimi.jp image/usr/lib/libsodium.so.23 opt/guitar/lib/ || fatal
mv image/usr/share/doc/libsodium23 usr/share/doc/guitar || fatal
mv image/usr/share/applications image/usr/share/icons usr/share/ || fatal

cat <<EOF >"$PKGNAME.tar.eepm.yaml"
name: $PRODUCT
version: $VERSION
summary: Git GUI client
url: https://github.com/soramimi/Guitar
EOF

erc pack "$PKGNAME.tar" opt usr || fatal
return_tar "$PKGNAME.tar"

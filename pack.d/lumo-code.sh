#!/bin/sh

TAR="$1"
RETURNTARNAME="$2"
VERSION="$3"
URL="$4"

. $(dirname $0)/common.sh

[ -n "$VERSION" ] || VERSION="$(basename "$(dirname "$URL")")"
[ -n "$VERSION" ] || fatal "Can't get package version"

erc -C usr/bin unpack "$TAR" || fatal
[ -x usr/bin/lumo ] || fatal "The archive has no executable lumo binary"

PKGNAME=$PRODUCT-$VERSION

erc pack "$PKGNAME.tar" usr/bin/lumo || fatal

cat <<EOF >"$PKGNAME.tar.eepm.yaml"
name: $PRODUCT
group: Development/Tools
license: GPL-3.0
url: https://github.com/ProtonLumo/lumo-code
summary: Lumo Code, the AI coding assistant by Proton
description: Lumo Code is Proton's AI coding assistant for the terminal.
EOF

return_tar "$PKGNAME.tar"

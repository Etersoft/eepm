#!/bin/sh

TAR="$1"
RETURNTARNAME="$2"
VERSION="$3"

. $(dirname $0)/common.sh

[ -n "$VERSION" ] || fatal "can't pack with empty VERSION"
PKGNAME=$PRODUCT-$VERSION

install -D -m755 "$TAR" usr/bin/herdr || fatal

erc pack "$PKGNAME.tar" usr || fatal

return_tar "$PKGNAME.tar"

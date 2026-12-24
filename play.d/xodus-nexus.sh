#!/bin/sh

PKGNAME=Xodus-Nexus
SUPPORTEDARCHES="x86_64"
VERSION="$2"
DESCRIPTION='Xbox-inspired Microsoft Store game launcher for Linux'
DESCRIPTION_ru="Лаунчер игр Microsoft Store в стиле Xbox для Linux"
URL="https://github.com/domsvoboda/xodus-nexus"

. $(dirname $0)/common.sh

if [ "$VERSION" = "*" ] ; then
    PKGURL=$(get_github_url "$URL" "$PKGNAME-$VERSION-x86_64.AppImage")
else
    PKGURL="$URL/releases/download/v$VERSION/$PKGNAME-$VERSION-x86_64.AppImage"
fi

install_pkgurl

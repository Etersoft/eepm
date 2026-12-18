#!/bin/sh

PKGNAME=affinity
SUPPORTEDARCHES="x86_64"
VERSION="$2"
DESCRIPTION="Affinity creative suite (Wine based) from Linux-Affinity-Installer"
URL="https://github.com/ryzendew/Linux-Affinity-Installer"

. $(dirname $0)/common.sh

if [ "$VERSION" = "*" ] ; then
    PKGURL="$(get_github_url "$URL" "Affinity-*-x86_64.AppImage")"
    [ -n "$PKGURL" ] || fatal "Can't get latest Affinity AppImage"
    VERSION="$(basename "$PKGURL" | sed -e 's|^Affinity-||' -e 's|-x86_64\.AppImage$||')"
else
    PKGURL="$URL/releases/download/$VERSION/Affinity-$VERSION-x86_64.AppImage"
fi

install_pack_pkgurl $VERSION

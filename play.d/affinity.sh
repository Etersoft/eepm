#!/bin/sh

PKGNAME=affinity
SUPPORTEDARCHES="x86_64"
VERSION="$2"
RELEASE="$3"
DESCRIPTION="Free graphic design editor from Canva: vector, photo editor and page layout in one app (via Wine)"
DESCRIPTION_ru="Бесплатный графический редактор от Canva: вектор, фоторедактор и вёрстка в одном приложении (через Wine)"
URL="https://github.com/ryzendew/Linux-Affinity-Installer"

. $(dirname $0)/common.sh

if [ "$VERSION" = "*" ] ; then
    PKGURL="$(get_github_url "$URL" "Affinity-*-x86_64.AppImage")"
    [ -n "$PKGURL" ] || fatal "Can't get latest Affinity AppImage"
    VERSION="$(basename "$PKGURL" | sed -e 's|^Affinity-||' -e 's|-x86_64\.AppImage$||')"
else
    case "$RELEASE" in
        ''|'*') ;;
        *) VERSION="$VERSION-$RELEASE" ;;
    esac
    VERSION="$(echo "$VERSION" | sed 's|+|-|g')"
    PKGURL="$URL/releases/download/$VERSION/Affinity-$VERSION-x86_64.AppImage"
fi

install_pack_pkgurl $VERSION

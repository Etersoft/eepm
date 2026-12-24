#!/bin/sh

PKGNAME=solidcraft
SUPPORTEDARCHES="x86_64 aarch64"
VERSION="$2"
DESCRIPTION="An open-source parametric 3D CAD application"
DESCRIPTION_ru="Открытое приложение параметрического 3D-САПР"
URL="https://github.com/tangency-labs/solidcraft"

. $(dirname "$0")/common.sh

arch="$(epm print info -a)"
case "$(epm print info -p)" in
    rpm)
        pkgtype=rpm
        ;;
    *)
        pkgtype=deb
        ;;
esac

if [ "$VERSION" = "*" ] ; then
    PKGURL=$(get_github_url "$URL" "$PKGNAME-*-linux-$arch.$pkgtype")
else
    PKGURL="$URL/releases/download/v$VERSION/$PKGNAME-$VERSION-linux-$arch.$pkgtype"
fi

install_pkgurl

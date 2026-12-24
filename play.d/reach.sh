#!/bin/sh

PKGNAME=reach
SUPPORTEDARCHES="x86_64"
VERSION="$2"
RELEASE="$3"
DESCRIPTION=" A modern, cross-platform SSH client and remote management tool."
DESCRIPTION_ru="Современный кроссплатформенный SSH-клиент и инструмент удалённого управления"
URL="https://github.com/alexandrosnt/Reach"

. $(dirname $0)/common.sh

case $(epm print info -p) in
    rpm)
        if [ "$VERSION" != "*" ] && [ "$RELEASE" = "*" ] ; then
            RELEASE=1
        fi
        mask="Reach-${VERSION}-${RELEASE}.x86_64.rpm"
        ;;
    *)
        mask="Reach_${VERSION}_amd64.deb"
        ;;
esac

if [ "$VERSION" = "*" ] ; then
    PKGURL=$(get_github_url "$URL" "$mask")
else
    PKGURL="$URL/releases/download/v${VERSION}/$mask"
fi

install_pkgurl


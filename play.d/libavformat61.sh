#!/bin/sh

PKGNAME=libavformat61-compat
SUPPORTEDARCHES="x86_64"
VERSION="$2"
RELEASE="$3"
DESCRIPTION="FFmpeg 7 libavformat compatibility library for ALT Sisyphus"
DESCRIPTION_ru="Библиотека совместимости libavformat из FFmpeg 7 для ALT Sisyphus"
URL="https://mirror.yandex.ru/altlinux/p11/branch/x86_64/RPMS.classic/"

. $(dirname $0)/common.sh

[ "$(epm print info -e)" = "ALTLinux/Sisyphus" ] || fatal "This compatibility package is only for ALT Sisyphus"

if [ "$VERSION" != "*" ] && [ "$RELEASE" != "*" ] ; then
    PKGURL="${URL}libavformat61-$VERSION-$RELEASE.x86_64.rpm"
else
    PKGURL="$(eget --list --latest "$URL" "libavformat61-$VERSION-$RELEASE.x86_64.rpm")"
fi

install_pack_pkgurl

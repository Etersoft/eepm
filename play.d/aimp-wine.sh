#!/bin/sh

PKGNAME=aimp-wine
SUPPORTEDARCHES="x86_64"
VERSION="$2"
DESCRIPTION="AIMP (Wine based audio player) from the official site"
DESCRIPTION_ru="AIMP (аудиоплеер для Wine) с официального сайта"
URL="https://www.aimp.ru/?do=download&os=linux"

. $(dirname $0)/common.sh

pkgtype="$(epm print info -p)"

if ! is_command wine ; then
    epm play wine || fatal
fi

warn_version_is_not_supported

case $pkgtype in
    deb)
        PKGURL="https://www.aimp.ru/?do=download.file&id=26"
        ;;
    *)
        PKGURL="https://www.aimp.ru/?do=download.file&id=32"
        ;;
esac

install_pkgurl

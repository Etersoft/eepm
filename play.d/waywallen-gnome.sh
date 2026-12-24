#!/bin/sh

PKGNAME=waywallen-gnome
SUPPORTEDARCHES="x86_64 aarch64"
VERSION="$2"
DESCRIPTION="Waywallen desktop integration for GNOME Shell"
DESCRIPTION_ru="Интеграция Waywallen с рабочим столом GNOME Shell"
URL="https://github.com/waywallen/waywallen-display"

. $(dirname $0)/common.sh

arch="$(epm print info -a)"

if [ "$VERSION" = "*" ] ; then
    release_url="$(eget --get-real-url "$URL/releases/latest")"
    case "$release_url" in
        "$URL"/releases/tag/v[0-9]*) VERSION="${release_url##*/v}" ;;
        *) fatal "Can't determine latest Waywallen GNOME integration version" ;;
    esac
fi
PKGURL="$URL/releases/download/v$VERSION/$PKGNAME-$VERSION-$arch.zip"

install_pkgurl || exit

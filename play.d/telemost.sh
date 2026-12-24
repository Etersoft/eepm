#!/bin/sh

PKGNAME=telemost
SUPPORTEDARCHES="x86_64"
VERSION="$2"
DESCRIPTION='Unofficial Yandex Telemost client for Linux'
DESCRIPTION_ru="Неофициальный клиент Яндекс Телемоста для Linux"
URL="https://github.com/Miron200683/telemost"

scriptdir="$(dirname "$0")"
. "$scriptdir/common.sh"

if [ "$VERSION" = "*" ] ; then
    PKGURL="$(get_github_url "$URL" "Yandex-Telemost-*-x86_64.appimage")"
else
    PKGURL="$URL/releases/download/v$VERSION/Yandex-Telemost-$VERSION-x86_64.appimage"
fi

install_pack_pkgurl

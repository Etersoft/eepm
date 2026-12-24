#!/bin/sh

PKGNAME=mostik
SUPPORTEDARCHES="x86_64"
VERSION="$2"
DESCRIPTION='Mostik - unofficial Yandex Telemost client for chats and video calls'
DESCRIPTION_ru="Mostik - неофициальный клиент Яндекс Телемоста для чатов и видеозвонков"
URL="https://github.com/mostik-dev/Mostik"

scriptdir="$(dirname "$0")"
. "$scriptdir/common.sh"

if [ "$VERSION" = "*" ] ; then
    VERSION="$(get_github_tag "$URL")" || fatal "Can't get Mostik version"
fi

PKGURL="$URL/releases/download/v$VERSION/Mostik_linux_amd64.AppImage"
install_pack_pkgurl "$VERSION"

#!/bin/sh

PKGNAME=teamspeak
SUPPORTEDARCHES="x86_64"
VERSION="$2"
DESCRIPTION="TeamSpeak Client for Linux from the official site"
DESCRIPTION_ru="Клиент TeamSpeak для Linux с официального сайта"
URL="https://www.teamspeak.com/"

. $(dirname $0)/common.sh

if [ "$VERSION" = "*" ] || [ -n "$CHECKED_VERSION" ] ; then
    PKGURL="$(eget -q -O- "${URL}en/downloads/" |
        grep -oE 'https://files\.teamspeak-services\.com/pre_releases/client/[^/"[:space:]]+/teamspeak-client\.tar\.(xz|gz)' | head -n1)"
else
    VERSION="$(printf '%s\n' "$VERSION" | sed 's/\.beta/-beta/')"
    release_url="https://files.teamspeak-services.com/pre_releases/client/$VERSION"
    PKGURL="$release_url/teamspeak-client.tar.xz"
    eget --check-url "$PKGURL" || PKGURL="$release_url/teamspeak-client.tar.gz"
fi

install_pack_pkgurl

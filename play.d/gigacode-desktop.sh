#!/bin/sh

PKGNAME=gigacode-desktop
SUPPORTEDARCHES="x86_64"
VERSION="$2"
DESCRIPTION='GigaCode Desktop — AI assistant for development and office tasks'
DESCRIPTION_ru="GigaCode Desktop - ИИ-ассистент для разработки и офисных задач"
URL="https://gigacode.ru/"

. "$(dirname "$0")/common.sh"

if [ "$VERSION" = "*" ] ; then
    PKGURL="$(fetch_url https://gigacode.ru/jarvis/versions | epm --inscript --quiet tool json -b | awk -F '\t' '
        $1 ~ /^\[[0-9]+,"type"\]$/ { type=$2 }
        $1 ~ /^\[[0-9]+,"download"\]$/ && type ~ /DESKTOP_LINUX/ { url=$2; gsub(/"/, "", url); print url }' | tail -n1)"
    [ -n "$PKGURL" ] || fatal "Can't find latest GigaCode Desktop build"
else
    PKGURL="https://gigacode.ru/plugins/gigacode-desktop-linux-$VERSION.zip"
fi
install_pack_pkgurl

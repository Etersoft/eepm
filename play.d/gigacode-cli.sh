#!/bin/sh

PKGNAME=gigacode-cli
SUPPORTEDARCHES="x86_64"
VERSION="$2"
DESCRIPTION='GigaCode CLI — AI coding assistant for the terminal'
DESCRIPTION_ru="GigaCode CLI - ИИ-ассистент для программирования в терминале"
URL="https://gigacode.ru/"

. "$(dirname "$0")/common.sh"

if [ "$VERSION" = "*" ] ; then
    PKGURL="$(fetch_url https://gigacode.ru/jarvis/versions | epm --inscript --quiet tool json -b | awk -F '\t' '
        $1 ~ /^\[[0-9]+,"type"\]$/ { type=$2 }
        $1 ~ /^\[[0-9]+,"download"\]$/ && type ~ /CLI_LINUX/ { url=$2; gsub(/"/, "", url); print url }' | tail -n1)"
    [ -n "$PKGURL" ] || fatal "Can't find latest GigaCode CLI build"
else
    PKGURL="https://gigacode.ru/plugins/gigacode-cli-linux-$VERSION.tar.gz"
fi
install_pack_pkgurl

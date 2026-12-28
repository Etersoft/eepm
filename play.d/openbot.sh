#!/bin/sh

PKGNAME=OpenBot
SUPPORTEDARCHES="x86_64 aarch64"
VERSION="$2"
DESCRIPTION="OpenBot - workspace for AI agents"
DESCRIPTION_ru="OpenBot — рабочее пространство для ИИ-агентов"
URL="https://github.com/openbot-hub/openbot"

. $(dirname $0)/common.sh

arch="$SYSTEMARCH"
[ "$arch" != "aarch64" ] || arch=arm64

if [ "$VERSION" = "*" ] ; then
    PKGURL=$(get_github_url "$URL" "OpenBot-*-$arch.AppImage")
else
    PKGURL="$URL/releases/download/v$VERSION/OpenBot-$VERSION-$arch.AppImage"
fi

install_pkgurl

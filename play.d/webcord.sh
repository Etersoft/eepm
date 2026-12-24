#!/bin/sh

PKGNAME=WebCord
SUPPORTEDARCHES="x86_64 aarch64"
VERSION="$2"
DESCRIPTION="A Discord and Spacebar client implemented directly without Discord API from the official github"
DESCRIPTION_ru="Клиент Discord и Spacebar, реализованный напрямую без Discord API, с официального GitHub"
URL="https://github.com/SpacingBat3/WebCord"

. $(dirname $0)/common.sh

arch="$(epm print info -a)"
case "$arch" in
    x86_64)
        arch=x64
        ;;
    aarch64)
        arch=arm64
        ;;
    *)
        fatal "$arch arch is not supported"
        ;;
esac


pkgtype=AppImage

PKGURL=$(get_github_url "https://github.com/SpacingBat3/WebCord/" "WebCord-$VERSION-$arch.$pkgtype")

install_pkgurl

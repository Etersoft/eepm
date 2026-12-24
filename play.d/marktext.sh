#!/bin/sh

PKGNAME=marktext
SUPPORTEDARCHES="x86_64 aarch64"
VERSION="$2"
DESCRIPTION='Open-source Markdown editor'
DESCRIPTION_ru="Markdown-редактор с открытым исходным кодом"
URL="https://github.com/marktext/marktext"

. $(dirname $0)/common.sh

asset_prefix=marktext-linux
[ "$SYSTEMARCH" != "aarch64" ] || asset_prefix=marktext-linux-arm64

if [ "$VERSION" = "*" ] ; then
    PKGURL=$(get_github_url "$URL" "$asset_prefix-[0-9]*\.AppImage$")
else
    PKGURL="$URL/releases/download/v$VERSION/$asset_prefix-$VERSION.AppImage"
fi

install_pkgurl

#!/bin/sh

PKGNAME=radarr
SUPPORTEDARCHES="x86_64 aarch64 armhf"
VERSION="$2"
DESCRIPTION="Radarr movie library manager"
DESCRIPTION_ru="Radarr - менеджер библиотеки фильмов"
URL="https://github.com/Radarr/Radarr"

. $(dirname $0)/common.sh

arch="$(epm print info -a)"
case "$arch" in
    x86_64)
        arch="x64" ;;
    aarch64)
        arch="arm64" ;;
    armhf)
        arch="arm" ;;
esac

if [ "$VERSION" = "*" ] ; then
    PKGURL=$(get_github_url "$URL" "*.linux-core-${arch}.tar.gz")
else
    PKGURL="$URL/releases/download/v${VERSION}/Radarr.master.${VERSION}.linux-core-${arch}.tar.gz"
fi

install_pack_pkgurl

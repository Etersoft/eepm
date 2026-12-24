#!/bin/sh

PKGNAME=v2rayn
SUPPORTEDARCHES="x86_64 aarch64"
VERSION="$2"
DESCRIPTION="A GUI client for Windows, Linux and macOS, support Xray core and sing-box-core and others"
DESCRIPTION_ru="Графический клиент для Windows, Linux и macOS с поддержкой Xray, sing-box и других ядер"
URL="https://github.com/2dust/v2rayN"

. $(dirname $0)/common.sh

export EPM_REPACK_SCRIPT=v2rayN

arch="$(epm print info -a)"
case "$arch" in
    x86_64)
        arch="64"
        ;;
    arm64 | aarch64)
        arch="arm64"
        ;;
esac

if [ "$VERSION" = "*" ]; then
    PKGURL=$(get_github_url "https://github.com/2dust/v2rayN/" "v2rayN-linux-${arch}.deb")
else
    PKGURL="https://github.com/2dust/v2rayN/releases/download/$VERSION/v2rayN-linux-${arch}.deb"
fi

install_pkgurl

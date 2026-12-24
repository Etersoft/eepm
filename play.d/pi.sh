#!/bin/sh

PKGNAME=pi
SUPPORTEDARCHES="x86_64 aarch64"
VERSION="$2"
DESCRIPTION="A terminal-based coding agent with multi-model support, mid-session model switching, and a simple CLI for headless coding tasks"
DESCRIPTION_ru="Терминальный ИИ-агент для программирования с поддержкой нескольких моделей, переключением моделей в сессии и простым CLI для задач без интерфейса"
URL="https://github.com/earendil-works/pi"

. $(dirname $0)/common.sh

arch="$(epm print info -a)"

case "$arch" in
    x86_64)
        ARCH="x64"
        ;;
    aarch64)
        ARCH="arm64"
        ;;
esac

if [ "$VERSION" = "*" ]; then
    PKGURL=$(get_github_url "https://github.com/earendil-works/pi" "pi-linux-$ARCH.tar.gz")
else
    PKGURL="https://github.com/earendil-works/pi/releases/download/v$VERSION/pi-linux-$ARCH.tar.gz"
fi

install_pack_pkgurl

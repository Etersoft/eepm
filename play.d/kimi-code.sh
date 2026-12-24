#!/bin/sh

PKGNAME=kimi-code
SUPPORTEDARCHES="x86_64 aarch64"
VERSION="$2"
DESCRIPTION="Kimi Code CLI - AI coding agent from Moonshot AI"
DESCRIPTION_ru="Kimi Code CLI - ИИ-агент для программирования от Moonshot AI"
URL="https://github.com/MoonshotAI/kimi-code"

. $(dirname $0)/common.sh

arch="$(epm print info -a)"

case "$arch" in
    x86_64)
        arch=x64
        ;;
    aarch64)
        arch=arm64
        ;;
esac

if [ "$VERSION" != "*" ] ; then
    PKGURL="$URL/releases/download/%40moonshot-ai/kimi-code%40$VERSION/kimi-code-linux-$arch.zip"
fi

if [ "$VERSION" = "*" ] || { [ -n "$CHECKED_VERSION" ] && ! eget --check-url "$PKGURL" ; } ; then
    # The repository also publishes the desktop app and CLI canary releases.
    PKGURL="$(get_github_release_info "$URL" | __get_github_download_urls |
        grep -E "/%40moonshot-ai/kimi-code%40[0-9]+\.[0-9]+\.[0-9]+/kimi-code-linux-$arch\.zip\$" | head -n1)"
fi

install_pack_pkgurl

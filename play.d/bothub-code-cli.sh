#!/bin/sh

PKGNAME=bothub-code-cli
SUPPORTEDARCHES="x86_64 aarch64"
VERSION="$2"
DESCRIPTION="BotHub Code CLI - AI coding agent for the terminal"
DESCRIPTION_ru="BotHub Code CLI - ИИ-агент для программирования в терминале"
URL="https://github.com/bothubcode/Code"

. "$(dirname "$0")/common.sh"

if [ "$VERSION" = "*" ] ; then
    VERSION=$(get_github_tag "$URL") || exit 1
fi

case "$(epm print info -a)" in
    x86_64) arch=x64-baseline ;;
    aarch64) arch=arm64 ;;
esac

PKGURL="$URL/releases/download/v$VERSION/bothub-code-linux-$arch.tar.gz"
install_pack_pkgurl

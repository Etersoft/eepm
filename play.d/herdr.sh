#!/bin/sh

PKGNAME=herdr
SUPPORTEDARCHES="x86_64 aarch64"
VERSION="$2"
DESCRIPTION="Terminal multiplexer for humans and AI agents"
DESCRIPTION_ru="Терминальный мультиплексор для людей и ИИ-агентов"
URL="https://herdr.dev/"

. $(dirname $0)/common.sh

arch="$(epm print info -a)"
repo="https://github.com/herdrdev/herdr"

if [ "$VERSION" = "*" ] ; then
    VERSION="$(get_github_tag "$repo/")" || exit 1
fi

PKGURL="$repo/releases/download/v$VERSION/herdr-linux-$arch"

install_pack_pkgurl "$VERSION"

#!/bin/sh

BASEPKGNAME=codex
SUPPORTEDARCHES="x86_64 aarch64"
PRODUCTALT="'' preview voice"
VERSION="$2"
DESCRIPTION="Codex CLI is a coding agent from OpenAI that runs locally on your computer."
DESCRIPTION_ru="Codex CLI - агент для программирования от OpenAI, работающий локально на вашем компьютере"
URL="https://github.com/openai/codex"

. $(dirname $0)/common.sh

arch="$(epm print info -a)"
arch="$arch-unknown-linux-musl"

if [ "$PKGNAME" = "$BASEPKGNAME-preview" ] && { [ "$VERSION" = 0 ] || [ "$VERSION" = "*" ] ; } ; then
    # The catalog can report 0 for preview. Skip stable releases and signatures.
    PKGURL=$(get_github_url "$URL" "rust-v*-*/codex-package-$arch.tar.gz$" prerelease)
elif [ "$VERSION" = "*" ] ; then
    PKGURL=$(get_github_url "$URL" "codex-package-$arch.tar.gz")
else
    tag="rust-v$VERSION"
    PKGURL="https://github.com/openai/codex/releases/download/$tag/codex-package-$arch.tar.gz"
fi

install_pack_pkgurl

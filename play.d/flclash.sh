#!/bin/sh

PKGNAME=FlClash
SUPPORTEDARCHES="x86_64 aarch64"
VERSION="$2"
DESCRIPTION="A multi-platform proxy client based on ClashMeta, simple and easy to use"
DESCRIPTION_ru="Кроссплатформенный прокси-клиент на основе ClashMeta, простой и удобный"
URL="https://github.com/chen08209/FlClash"

. $(dirname $0)/common.sh

arch=$(epm print info --debian-arch)

# Package version carries build metadata (0.9.7+2026122018), while the GitHub
# release tag and asset name use only the base version (v0.9.7).
VERSION="${VERSION%%+*}"

PKGURL=$(get_github_url https://github.com/chen08209/FlClash "FlClash-$VERSION-linux-$arch.deb")

install_pkgurl

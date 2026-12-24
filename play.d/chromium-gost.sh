#!/bin/sh

# filename does not contain -stable, but package name with -stable
PKGNAME=chromium-gost-stable
REPOPKGNAME=chromium-gost
SUPPORTEDARCHES="x86_64"
VERSION="$2"
DESCRIPTION="Chromium with GOST support from the official site"
DESCRIPTION_ru="Chromium с поддержкой ГОСТ с официального сайта"
URL="https://github.com/deemru/chromium-gost/"

. $(dirname $0)/common.sh

#arch=$(epm print info --distro-arch)
arch=amd64
pkgtype=deb

PKGURL="$(get_github_url "https://github.com/deemru/chromium-gost/" "chromium-gost-$VERSION-linux-$arch.$pkgtype")"

install_pkgurl

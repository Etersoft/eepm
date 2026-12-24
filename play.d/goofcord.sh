#!/bin/sh

PKGNAME=goofcord
SUPPORTEDARCHES="x86_64 aarch64"
VERSION="$2"
DESCRIPTION="The highly configurable and privacy minded discord client"
DESCRIPTION_ru="Гибко настраиваемый клиент Discord с вниманием к конфиденциальности"
URL="https://github.com/Milkshiift/GoofCord/"

. $(dirname $0)/common.sh

arch="$(epm print info --debian-arch)"

pkgtype=deb

PKGURL=$(get_github_url "https://github.com/Milkshiift/GoofCord/" "GoofCord-$VERSION-linux-$arch.$pkgtype")

install_pkgurl

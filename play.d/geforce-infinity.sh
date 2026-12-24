#!/bin/sh

PKGNAME=GeForceInfinity
SUPPORTEDARCHES="x86_64"
VERSION="$2"
DESCRIPTION='Is a next-gen application designed to enhance the GeForce NOW experience'
DESCRIPTION_ru="GeForce Infinity - приложение нового поколения для расширения возможностей GeForce NOW"
URL="https://github.com/AstralVixen/GeForce-Infinity"

. $(dirname $0)/common.sh

arch=x86_64
if [ "$VERSION" = "*" ] ; then
    PKGURL=$(get_github_url "https://github.com/AstralVixen/GeForce-Infinity" "GeForceInfinity-linux-${VERSION}-$arch.AppImage")
else
    PKGURL="https://github.com/AstralVixen/GeForce-Infinity/releases/download/$VERSION/GeForceInfinity-linux-${VERSION}-$arch.AppImage"
fi

install_pkgurl

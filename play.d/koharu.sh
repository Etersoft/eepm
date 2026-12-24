#!/bin/sh

PKGNAME=koharu
VERSION="$2"
SUPPORTEDARCHES="x86_64 aarch64"
DESCRIPTION='ML-powered manga translator'
DESCRIPTION_ru="Переводчик манги на основе машинного обучения"
URL="https://github.com/koharu-rs/koharu"

. $(dirname $0)/common.sh

arch=$(epm print info --debian-arch)
pkgtype=deb

if ! is_glibc_enough 2.39 ; then
    pkgtype=AppImage
    [ "$arch" = "arm64" ] && arch=aarch64
fi

# Upstream capitalized the release filenames in 0.113.0.
name=Koharu
if [ "$VERSION" != "*" ] && is_version_older "$VERSION" 0.113.0 ; then
    name=koharu
fi

mask="${name}_${VERSION}_$arch.$pkgtype"
if [ "$VERSION" = "*" ] ; then
    PKGURL=$(get_github_url "$URL" "$mask$")
else
    PKGURL="$URL/releases/download/$VERSION/$mask"
fi

if [ "$pkgtype" = "AppImage" ] ; then
    install_pack_pkgurl
else
    install_pkgurl
fi

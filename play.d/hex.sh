#!/bin/sh

PKGNAME=hex
SUPPORTEDARCHES="x86_64 aarch64"
VERSION="$2"
DESCRIPTION="Local voice dictation, meeting transcription and screen annotations by the OpenCode team"
DESCRIPTION_ru="Локальная диктовка, транскрибация встреч и аннотации экрана от команды OpenCode"
URL="https://github.com/anomalyco/hex"

. $(dirname $0)/common.sh

arch="$(epm print info --debian-arch)"
[ "$arch" = amd64 ] && arch=x64

pkgtype="$(epm print info -p)"
case "$pkgtype" in
    rpm|deb) ;;
    *) fatal "Unsupported package type: $pkgtype" ;;
esac

mask="$PKGNAME-$VERSION-linux-$arch.$pkgtype"

if [ "$VERSION" = "*" ] ; then
    PKGURL=$(get_github_url "$URL" "$mask")
else
    PKGURL="$URL/releases/download/v$VERSION/$mask"
fi

install_pkgurl

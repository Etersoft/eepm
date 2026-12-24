#!/bin/sh

PKGNAME=yaradio-yamusic
SUPPORTEDARCHES="x86_64"
VERSION="$2"
DESCRIPTION="Yandex Radio + Yandex Music - unofficial desktop application"
DESCRIPTION_ru="Яндекс Радио и Яндекс Музыка - неофициальное настольное приложение"
URL="https://github.com/dedpnd/yaradio-yamusic"

. $(dirname $0)/common.sh

arch=amd64
# https://github.com/dedpnd/yaradio-yamusic/releases/download/v1.0.6/yaradio-yamusic_1.0.6_amd64.deb
PKGURL=$(get_github_url "https://github.com/dedpnd/yaradio-yamusic/" "${PKGNAME}_${VERSION}_$arch.deb")

install_pkgurl

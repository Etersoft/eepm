#!/bin/sh

PKGNAME=lumo-code
SUPPORTEDARCHES="x86_64 aarch64"
VERSION="$2"
DESCRIPTION="Lumo Code: AI coding assistant for the terminal by Proton"
DESCRIPTION_ru="Lumo Code: ИИ-ассистент для программирования в терминале от Proton"
URL="https://github.com/ProtonLumo/lumo-code"

. $(dirname $0)/common.sh

RELEASES="https://lumo.protondownload.com/code"
if [ "$VERSION" = "*" ] ; then
    VERSION="$(fetch_url "$RELEASES/latest/VERSION")" || fatal "Can't get Lumo Code version"
fi
VERSION="${VERSION#v}"

arch="$(epm print info -a)"
PKGURL="$RELEASES/$VERSION/lumo-$arch-unknown-linux-musl.tar.gz"

install_pack_pkgurl "$VERSION"

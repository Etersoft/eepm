#!/bin/sh

PKGNAME=orca-ide
SUPPORTEDARCHES="x86_64 aarch64"
VERSION="$2"
DESCRIPTION='Orca - IDE for running multiple AI coding agents in parallel'
DESCRIPTION_ru="Orca - IDE для параллельного запуска нескольких ИИ-агентов программирования"
URL="https://github.com/stablyai/orca"

. "$(dirname $0)/common.sh"

case "$(epm print info -p)" in
    rpm)
        asset="$PKGNAME-$VERSION.$(epm print info -a).rpm"
        ;;
    *)
        asset="${PKGNAME}_${VERSION}_$(epm print info --debian-arch).deb"
        ;;
esac

if [ "$VERSION" = "*" ] ; then
    PKGURL="$(get_github_url "$URL" "$asset")"
else
    PKGURL="$URL/releases/download/v$VERSION/$asset"
fi

install_pkgurl

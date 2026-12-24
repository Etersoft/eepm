#!/bin/sh

PKGNAME=prism
SUPPORTEDARCHES="x86_64"
VERSION="$2"
RELEASE="${3:-1}"
DESCRIPTION="A cross-platform download manager with browser integration"
DESCRIPTION_ru="Кроссплатформенный менеджер загрузок с интеграцией в браузер"
URL="https://github.com/FortoGraphy/prism-download-manager"

. $(dirname $0)/common.sh

case "$(epm print info -p)" in
    rpm)
        pattern='Prism-*-*.x86_64.rpm'
        filename="Prism-${VERSION}-${RELEASE}.x86_64.rpm"
        ;;
    *)
        pattern='Prism_*_amd64.deb'
        filename="Prism_${VERSION}_amd64.deb"
        ;;
esac

if [ "$VERSION" = "*" ] ; then
    PKGURL=$(get_github_url "$URL" "$pattern")
else
    PKGURL="$URL/releases/download/v$VERSION/$filename"
fi

install_pkgurl

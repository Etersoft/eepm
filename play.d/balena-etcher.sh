#!/bin/sh

PKGNAME=balena-etcher
SUPPORTEDARCHES="x86_64"
VERSION="$2"
DESCRIPTION="Flash OS images to SD cards & USB drives, safely and easily"
DESCRIPTION_ru="Безопасная и простая запись образов ОС на SD-карты и USB-накопители"
URL="https://etcher.io/"

. $(dirname $0)/common.sh

mask="balena-etcher_${VERSION}_amd64.deb"

if [ "$VERSION" = "*" ] ; then
    PKGURL=$(eget --list --latest https://github.com/balena-io/etcher/releases "$mask")
else
    PKGURL="https://github.com/balena-io/etcher/releases/download/v$VERSION/${PKGNAME}_${VERSION}_amd64.deb"
fi

install_pkgurl

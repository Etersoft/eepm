#!/bin/sh

PKGNAME=sejda-desktop
SUPPORTEDARCHES="x86_64"
VERSION="$2"
DESCRIPTION="Sejda PDF Desktop - PDF editor (edit, merge, split, compress, convert, OCR)"
DESCRIPTION_ru="Sejda PDF Desktop - редактор PDF (редактирование, объединение, разделение, сжатие, конвертация, OCR)"
URL="https://www.sejda.com/desktop"

. $(dirname $0)/common.sh

if [ "$VERSION" = "*" ] ; then
    VERSION="$(fetch_url "$URL" | grep -oE "sejda-desktop_[0-9.]+_amd64\.deb" | head -n1 | sed -e 's|sejda-desktop_||' -e 's|_amd64\.deb||')"
    [ -n "$VERSION" ] || fatal "Can't get version from $URL"
fi

PKGURL="https://downloads.sejda-cdn.com/sejda-desktop_${VERSION}_amd64.deb"

install_pkgurl

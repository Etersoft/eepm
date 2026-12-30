#!/bin/sh

PKGNAME=jdownloader2
SUPPORTEDARCHES="x86_64"
VERSION="$2"
DESCRIPTION="Download management tool that makes downloading as easy and fast as it should be"
DESCRIPTION_ru="Инструмент управления загрузками, делающий скачивание таким простым и быстрым, каким оно должно быть"
URL="https://jdownloader.org/jdownloader2"

scriptdir=$(dirname "$0")
. "$scriptdir/common.sh"

PKGURL="https://installer.jdownloader.org/JDownloader.jar"

# The launcher URL is fixed. Only packaging needs the date from the page head.
if [ -z "$print_url" ] && [ -z "$CHECKED_VERSION" ] ; then
    warn_version_is_not_supported
    PAGE="$(eget -H 'Range:bytes=0-8191' -O- "$URL")" || fatal "Can't load $URL."
    VERSION=$(echo "$PAGE" | sed -n 's|.*<meta name="date" content="\([0-9][0-9][0-9][0-9]\)-\([0-9][0-9]\)-\([0-9][0-9]\).*|\1\2\3|p' | head -n1)
    [ -n "$VERSION" ] || fatal "Can't find JDownloader version date."
fi

install_pack_pkgurl "$VERSION"

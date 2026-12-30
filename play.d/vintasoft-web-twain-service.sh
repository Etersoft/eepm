#!/bin/sh

PKGNAME=VintasoftWebTwainService
SUPPORTEDARCHES="x86_64"
VERSION="$2"
DESCRIPTION="Vintasoft Web TWAIN service (Linux edition)"
DESCRIPTION_ru="Служба Vintasoft Web TWAIN (редакция для Linux)"
URL="https://www.vintasoft.com/docs/vstwain-dotnet-web/Programming-Twain_Web-Vintasoft_Web_TWAIN_service_for_Linux.html"

scriptdir=$(dirname "$0")
. "$scriptdir/common.sh"

# Known versions have a stable URL, also used as the IPFS cache key.
case "$VERSION" in
    '*'|0)
        PKGURL=$(eget --list --latest "$URL" "$PKGNAME-*.rpm") || PKGURL=
        [ -n "$PKGURL" ] || fatal "Can't discover the latest $PKGNAME. Try epm play --ipfs vintasoft-web-twain-service without --latest."
        ;;
    *[!0-9.]*) fatal "Invalid $PKGNAME version: $VERSION" ;;
    *) PKGURL="https://www.vintasoft.com/zip/$PKGNAME-$VERSION.rpm" ;;
esac

if [ -n "$print_url" ] ; then
    echo "$PKGURL"
    exit 0
fi

# TODO: just pack /etc/systemd/system/kestrel-VintasoftWebTwainService.service (created after /register)
epm install --scripts "$PKGURL" || __suggest_ipfs_on_error

echo "Warning! This service scans your files (it was catched with long disk activity)!"

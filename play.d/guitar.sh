#!/bin/sh

PKGNAME=guitar
SUPPORTEDARCHES="x86_64"
VERSION="$2"
DESCRIPTION="Guitar - Git GUI client"
DESCRIPTION_ru="Guitar - графический Git-клиент"
URL="https://github.com/soramimi/Guitar"

. $(dirname $0)/common.sh

if [ "$VERSION" = "*" ] ; then
    VERSION=$(get_github_tag "https://github.com/soramimi/Guitar/")
    [ -n "$VERSION" ] || fatal "Can't get version"
    VERSION=$(echo "$VERSION" | sed 's/^v//')
fi

# Since 1.5.0 the DEB requires libsodium.so.23, unavailable on ALT and Fedora.
if [ "$PKGFORMAT" = "rpm" ] && ! is_version_older "$VERSION" 1.5.0 ; then
    PKGURL="$URL/releases/download/v$VERSION/Guitar-$VERSION-x86_64.AppImage"
    install_pack_pkgurl
    exit
fi

PKGURL="$URL/releases/download/v$VERSION/guitar_${VERSION}_amd64.deb"
install_pkgurl

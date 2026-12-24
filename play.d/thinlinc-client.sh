#!/bin/sh

PKGNAME=thinlinc-client
SUPPORTEDARCHES="x86_64 aarch64 armhf"
VERSION="$2"
RELEASE="$3"
DESCRIPTION="ThinLinc Client from the official site"
DESCRIPTION_ru="ThinLinc Client с официального сайта"
URL="https://www.cendio.com/thinlinc"

. $(dirname $0)/common.sh

pkgtype=$(epm print info -p)
arch="$(epm print info -a)"

# 4.21 switched from 32-bit ARM to AArch64. Only override automatic selection.
if [ "$arch" = "armhf" ] && { [ "$VERSION" = "*" ] || [ -n "$CHECKED_VERSION" ]; }; then
    VERSION="4.20.0"
    RELEASE="*"
fi
[ "$VERSION" != "*" ] || VERSION="4.21.0"
if [ "$RELEASE" = "*" ] ; then
    case "$VERSION" in
        4.20.0) RELEASE="4284" ;;
        4.21.0) RELEASE="4588" ;;
        *) fatal "Build number is unknown for version $VERSION" ;;
    esac
fi
VERSION="$VERSION-$RELEASE"

case "$pkgtype-$arch" in
    rpm-x86_64)
        file="thinlinc-client-$VERSION.x86_64.rpm"
        ;;
    rpm-aarch64)
        file="thinlinc-client-$VERSION.aarch64.rpm"
        ;;
    rpm-armhf)
        file="thinlinc-client-$VERSION.armv7hl.rpm"
        ;;
    *-x86_64)
        file="thinlinc-client_${VERSION}_amd64.deb"
        ;;
    *-aarch64)
        file="thinlinc-client_${VERSION}_arm64.deb"
        ;;
    *-armhf)
        file="thinlinc-client_${VERSION}_armhf.deb"
        ;;
esac

PKGURL="https://www.cendio.com/downloads/clients/$file"

install_pkgurl

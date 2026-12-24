#!/bin/sh

PKGNAME=wing-personal10
SUPPORTEDARCHES="x86_64"
VERSION="$2"
RELEASE="$3"
DESCRIPTION="Wing Python IDE Personal from the official site"
DESCRIPTION_ru="Wing Python IDE Personal с официального сайта"
URL="https://wingware.com/"

. $(dirname $0)/common.sh

# https://wingware.com/pub/wing-personal/10.0.2.0/wing-personal10_10.0.2-0_amd64.deb
# https://wingware.com/pub/wing-personal/10.0.2.0/wing-personal10-10.0.2-0.x86_64.rpm

BASEURL="https://wingware.com/pub/wing-personal"

if [ "$VERSION" = "*" ] ; then
    DIRVERSION="$(eget --list --latest "$BASEURL/10.*" | xargs -r basename)"
    [ -n "$DIRVERSION" ] || fatal "Can't get version from $BASEURL"
    VERSION="$(echo $DIRVERSION | sed -e 's|\.[0-9]$||')"
else
    DIRVERSION=$VERSION.0
fi

[ "$RELEASE" = "*" ] && RELEASE=0
arch=$(epm print info --distro-arch)

pkgtype=$(epm print info -p)
case $pkgtype in
    rpm)
        file="$PKGNAME-${VERSION}-$RELEASE.$arch.rpm"
        ;;
    deb)
        file="${PKGNAME}_${VERSION}-${RELEASE}_$arch.deb"
        ;;
esac

PKGURL="$BASEURL/$DIRVERSION/$file"

install_pkgurl

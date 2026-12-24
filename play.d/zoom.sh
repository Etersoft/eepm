#!/bin/sh

PKGNAME=zoom
SUPPORTEDARCHES="x86_64 x86"
VERSION="$2"
DESCRIPTION="Zoom client from the official site"
DESCRIPTION_ru="Клиент Zoom с официального сайта"
URL="https://zoom.us"

. $(dirname $0)/common.sh

[ "$VERSION" = "*" ] && VERSION="latest"

pkgtype=$(epm print info -p)
arch=$(epm print info --distro-arch)
case $arch in
    x86_64|amd64)
        arch=$arch ;;
    i586|i386)
        # latest does not work
        VERSION=5.4.53391.1108
        case "$pkgtype" in
            deb) arch=i386 ;;
            *) arch=i686 ;;
        esac ;;
    *)
        fatal "Unsupported arch $arch for $(epm print info -d)"
esac

# TODO: there are more complex distro dependent url
PKGURL="https://zoom.us/client/$VERSION/zoom_$arch.$pkgtype"

install_pkgurl

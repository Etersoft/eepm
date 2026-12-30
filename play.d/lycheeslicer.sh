#!/bin/sh

PKGNAME=lycheeslicer
SUPPORTEDARCHES="x86_64"
VERSION="$2"
DESCRIPTION="Lychee Slicer - A powerful and versatile Slicer for Resin and Filament 3D Printers from the official site"
DESCRIPTION_ru="Lychee Slicer - мощный и универсальный слайсер для фотополимерных и FDM-3D-принтеров с официального сайта"
URL="https://mango3d.io/downloads/"

scriptdir=$(dirname "$0")
. "$scriptdir/common.sh"

is_stdcpp_enough "11.0" || { VERSION="4.1.0" ; info "libstdc++ version below 11.0, we'll stick with the old version $VERSION" ; }

if [ "$VERSION" = "*" ]; then
    VERSION="$(eget -O- https://lychee.co/download-lychee-slicer | grep -oE 'version[^0-9]{1,20}[0-9]+[.][0-9]+[.][0-9]+' | head -n1 | grep -oE '[0-9]+[.][0-9]+[.][0-9]+')"
    [ -n "$VERSION" ] || fatal "Can't get latest $PKGNAME version"
fi

# Starting with 8, upstream only publishes an AppImage for Linux.
if ! is_version_older "$VERSION" 8.0.0 ; then
    PKGURL="https://mango-lychee.nyc3.cdn.digitaloceanspaces.com/LycheeSlicer-$VERSION-linux-x86_64.AppImage"
    [ -n "$print_url" ] || epm assure unsquashfs squashfs-tools || fatal
    install_pack_pkgurl "$VERSION"
    exit $?
fi

# they have broken require on libicu56 (in embedded libQt5 from 2016)
if [ -z "$print_url" ] && [ "$(epm print info -s)" = alt ] ; then
    epm installed libicu56 || epm play libicu56 || fatal
fi

PKGURL="https://mango-lychee.nyc3.cdn.digitaloceanspaces.com/LycheeSlicer-$VERSION.deb"

if [ -z "$print_url" ] && ! eget --check-url "$PKGURL" ; then
    # all previous versions return url to cdn with broken SSL (SSL connection broken only with wget or works only in a browser):
    # Connecting to mango-lychee.nyc3.cdn.digitaloceanspaces.com (mango-lychee.nyc3.cdn.digitaloceanspaces.com)|205.185.216.42|:443... connected.
    # Unable to establish SSL connection.
    if epm assure curl ; then
        export EGET_BACKEND=curl
    else
        PKGURL="$(echo $PKGURL | sed -e 's|mango-lychee.nyc3.cdn|mango-lychee.nyc3|')"
    fi
fi

install_pkgurl

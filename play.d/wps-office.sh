#!/bin/sh

PKGNAME=wps-office
SUPPORTEDARCHES="x86_64"
VERSION="$2"
DESCRIPTION="WPS Office for Linux from the official site"
DESCRIPTION_ru="WPS Office для Linux с официального сайта"
URL="https://www.wps.com/office/linux/"

. $(dirname $0)/common.sh

warn_version_is_not_supported

# The CDN redirects curl to a 404 HTML page for both package formats.
epm assure wget || fatal
export EGET_BACKEND=wget
BASEURL="https://wdl1.pcfg.cache.wpscdn.com/wpsdl/wpsoffice/download/linux"
case $(epm print info -p) in
    rpm) PKGURL="$BASEURL/wps-office.rpm" ;;
    *)   PKGURL="$BASEURL/wps-office.deb" ;;
esac

# repack always, even for deb system (remove bundled/broken libraries and fix desktop integration)
install_pkgurl --repack

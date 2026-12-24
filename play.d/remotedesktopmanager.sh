#!/bin/sh
PKGNAME=RemoteDesktopManager
SUPPORTEDARCHES="x86_64 aarch64"
VERSION="$2"
DESCRIPTION="Centralize, Manage and Secure Remote Connections"
DESCRIPTION_ru="Централизация, управление и защита удалённых подключений"
URL="https://devolutions.net/remote-desktop-manager/downloadfree/"

. $(dirname $0)/common.sh


pkgtype="$(epm print info -p)"
debarch="$(epm print info --debian-arch)"
rpmarch="$(epm print info -a)"

# ALT's rpm2cpio fails to unpack the upstream RPM; repack the DEB instead.
[ "$(epm print info -s)" = "alt" ] && pkgtype=deb

if [ "$VERSION" = "*" ] ; then
    VERSION=$(fetch_url https://devolutions.net/remote-desktop-manager/release-notes/linux/ | grep -o 'data-rn-version="[0-9.]*"' | head -n 1 | sed 's|.*="||;s|"||')
    [ -n "$VERSION" ] || fatal "Can't get latest version"
fi

case "$pkgtype" in
    rpm)
        # CamelCase in RPM name
        file="RemoteDesktopManager_${VERSION}_${rpmarch}.rpm" ;;
    *)
        # lowercase in DEBIAN/control
        file="RemoteDesktopManager_${VERSION}_${debarch}.deb" ;;
esac

PKGURL="https://cdn.devolutions.net/download/Linux/RDM/${VERSION}/${file}"

install_pkgurl

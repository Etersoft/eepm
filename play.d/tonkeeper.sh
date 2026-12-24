#!/bin/sh

PKGNAME=Tonkeeper
SUPPORTEDARCHES="x86_64 aarch64"
VERSION="$2"
RELEASE="$3"
DESCRIPTION="Tonkeeper desktop from the official site"
DESCRIPTION_ru="Настольное приложение Tonkeeper с официального сайта"
URL="https://tonkeeper.com/desktop"

. $(dirname $0)/common.sh

arch="$(epm print info --distro-arch)"
pkgtype="$(epm print info -p)"

# Upstream RPM fails to unpack with ALT's rpm2cpio/alien; repack the DEB there.
[ "$(epm print info -s)" = "alt" ] && pkgtype=deb

case "$pkgtype" in
    rpm)
        [ "$VERSION" = "*" ] && VERSION="[0-9]*" || VERSION="${VERSION}-${RELEASE}"
        filename="$(epm print constructname "$PKGNAME" "$VERSION" "$arch" rpm)"
        ;;
    *)
        [ "$(epm print info -p)" = "rpm" ] || override_pkgname "tonkeeper"
        arch="$(epm print info --debian-arch)"
        filename="tonkeeper_${VERSION}_$arch.deb"
        ;;
esac

# tonkeeper_26.11.6_amd64.deb / tonkeeper_26.11.6_arm64.deb
# Tonkeeper-26.11.6-1.x86_64.rpm / Tonkeeper-26.11.6-1.arm64.rpm
PKGURL="$(eget --list --latest https://github.com/tonkeeper/tonkeeper-web/releases "$filename")"

install_pkgurl

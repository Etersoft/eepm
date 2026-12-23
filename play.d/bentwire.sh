#!/bin/sh

PKGNAME=bentwire
SUPPORTEDARCHES="x86_64 aarch64"
VERSION="$2"
RELEASE="$3"
DESCRIPTION='Desktop characters (Microsoft Agent and Office Assistant formats) for Wayland'
URL="https://github.com/mschabhuettl/bentwire"

. $(dirname $0)/common.sh

if [ "$VERSION" != "*" ] ; then
    case "$RELEASE" in ''|'*') RELEASE=1 ;; esac
fi

case "$(epm print info -p)" in
    rpm)
        arch="$(epm print info -a)"
        mask="$PKGNAME-*-${RELEASE}.${arch}.rpm"
        filename="$PKGNAME-${VERSION}-${RELEASE}.${arch}.rpm"
        ;;
    *)
        arch="$(epm print info --debian-arch)"
        mask="${PKGNAME}_*-${RELEASE}_${arch}.deb"
        filename="${PKGNAME}_${VERSION}-${RELEASE}_${arch}.deb"
        ;;
esac

if [ "$VERSION" = "*" ] ; then
    PKGURL=$(get_github_url "$URL" "$mask")
else
    PKGURL="$URL/releases/download/v$VERSION/$filename"
fi

is_glibc_enough 2.39 || fatal 'bentwire requires glibc 2.39 or newer'

install_pkgurl

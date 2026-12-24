#!/bin/sh

PKGNAME=urserver
SUPPORTEDARCHES="x86_64 x86"
VERSION="$2"
DESCRIPTION="Unified Remote Server from the official site"
DESCRIPTION_ru="Unified Remote Server с официального сайта"
URL="https://www.unifiedremote.com/"

. $(dirname $0)/common.sh

warn_version_is_not_supported

pkgtype=$(epm print info -p)
arch="$(epm print info -a)"
case "$pkgtype-$arch" in
    rpm-x86_64)
        file="linux-x64-rpm"
        ;;
    rpm-x86)
        file="linux-x86-rpm"
        ;;
    *-x86)
        file="linux-x86-deb"
        ;;
    *-x86_64)
        file="linux-x64-deb"
        ;;
    *)
        fatal "$arch arch is not supported"
        ;;
esac

PKGURL="$(eget --get-real-url "https://www.unifiedremote.com/download/$file")"
case "$PKGURL" in
    *.rpm|*.deb) ;;
    *) fatal "Can't resolve the Unified Remote package download" ;;
esac

install_pkgurl

#!/bin/sh

PKGNAME=vuescan
SUPPORTEDARCHES="x86_64 x86 aarch64 armhf"
VERSION="$2"
DESCRIPTION="VueScan from the official site"
DESCRIPTION_ru="VueScan с официального сайта"
URL="https://www.hamrick.com/alternate-versions.html"

. $(dirname $0)/common.sh

warn_version_is_not_supported

arch="$(epm print info -a)"
case "$arch" in
    x86_64)
        file="vuex64"
        ;;
    x86)
        file="vuex32"
        ;;
    armhf)
        file="vuea32"
        ;;
    aarch64)
        file="vuea64"
        ;;
    *)
        fatal "$arch arch is not supported"
        ;;
esac

pkgtype="$(epm print info -p)"

# the current version is under files/, older ones under oldfiles/
# (--latest would pick oldfiles/ by URL sorting)
PKGURL="$(eget --list https://www.hamrick.com/alternate-versions.html "$file*.$pkgtype" | grep -v '/oldfiles/' | head -n1)"

install_pkgurl

#!/bin/sh

PKGNAME=softmaker-freeoffice
SUPPORTEDARCHES="x86_64"
VERSION="$2"
DESCRIPTION="SoftMaker Free Office from the official site"
DESCRIPTION_ru="SoftMaker Free Office с официального сайта"
TIPS="Run epm play freeoffice=<version> to install some specific version"
URL="https://www.freeoffice.com/en/support/installation/linux"

. $(dirname $0)/common.sh

if [ "$VERSION" = "*" ] ; then
    PKGURL="$(eget --list --latest "$URL" "softmaker-freeoffice-*-amd64.tgz")"
else
    # The catalog stores only the build number. Keep old 2024 links working.
    case "$VERSION" in
        12[0-9][0-9]) YEAR=2024 ;;
        *) YEAR=2026 ;;
    esac
    PKGURL="https://www.softmaker.net/down/softmaker-freeoffice-$YEAR-$VERSION-amd64.tgz"
fi

install_pack_pkgurl

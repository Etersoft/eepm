#!/bin/sh

PKGNAME=duplicati
SUPPORTEDARCHES=""
VERSION="$2"
DESCRIPTION="Duplicati from the official site"
DESCRIPTION_ru="Duplicati с официального сайта"
URL="https://www.duplicati.com/"

. $(dirname $0)/common.sh

warn_version_is_not_supported

PKGURL="$(eget -O /dev/stdout https://updates.duplicati.com/beta/latest-installers.js | grep -i -o -E '"url": "(.+)"' | cut -d'"' -f4 | grep "duplicati.*deb")"

install_pkgurl

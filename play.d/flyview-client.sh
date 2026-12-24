#!/bin/sh

PKGNAME=ipera-client
SUPPORTEDARCHES="x86_64"
VERSION="$2"
DESCRIPTION="FlyView Client from the official site"
DESCRIPTION_ru="FlyView Client с официального сайта"
URL="https://flyviewvms.ru/distro/flyview-client.deb"

. $(dirname $0)/common.sh

warn_version_is_not_supported

#PKG="$(eget --list --latest https://flyviewvms.ru/downloads/ "flyview-client*linux64.deb")"
PKGURL="https://flyviewvms.ru/distro/flyview-client.deb"

install_pkgurl

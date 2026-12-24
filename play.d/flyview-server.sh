#!/bin/sh

PKGNAME=ipera-mediaserver
SUPPORTEDARCHES="x86_64"
VERSION="$2"
DESCRIPTION="FlyView (Ipera) Server from the official site"
DESCRIPTION_ru="FlyView (Ipera) Server с официального сайта"
URL="https://flyviewvms.ru/distro/flyview-server.deb"

. $(dirname $0)/common.sh

warn_version_is_not_supported

#PKG="$(eget --list --latest https://flyviewvms.ru/downloads/ "flyview-server*linux64.deb")"
PKGURL="https://flyviewvms.ru/distro/flyview-server.deb"

install_pkgurl || exit

echo
echo "
Execute manually:
# groupadd -r ipera
# useradd -r -g ipera ipera
# chown ipera:ipera /var/lib/ipera
"

echo
echo "Note: run
# serv $PKGNAME on
to enable and start $PKGNAME system service
"

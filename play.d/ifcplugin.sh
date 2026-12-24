#!/bin/sh

PKGNAME=ifcplugin
SUPPORTEDARCHES="x86_64"
VERSION="$2"
DESCRIPTION="IFCPlugin (Gosuslugi portal browser plugin) from the official site"
DESCRIPTION_ru="IFCPlugin (браузерный плагин портала Госуслуги) с официального сайта"
URL="https://www.gosuslugi.ru/"

. $(dirname $0)/common.sh

warn_version_is_not_supported

pkgtype=$(epm print info -p)
case "$pkgtype" in
    rpm|deb) ;;
    *) fatal "Package type $pkgtype is not supported by IFCPlugin upstream" ;;
esac
PKGURL="https://ds-plugin.gosuslugi.ru/plugin/upload/assets/distrib/IFCPlugin-x86_64.$pkgtype"

install_pkgurl

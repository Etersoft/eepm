#!/bin/sh

PKGNAME=nagstamon
VERSION="$2"
DESCRIPTION="Desktop status monitor for Nagios, Icinga, Zabbix and other monitoring systems"
DESCRIPTION_ru="Настольный монитор состояния Nagios, Icinga, Zabbix и других систем мониторинга"
URL="https://nagstamon.de/"

. $(dirname $0)/common.sh

repo="https://github.com/HenriWahl/Nagstamon"
file="${PKGNAME}_${VERSION}_all.deb"
if [ "$VERSION" = "*" ] ; then
    PKGURL=$(get_github_url "$repo" "$file")
else
    PKGURL="$repo/releases/download/v$VERSION/$file"
fi

install_pkgurl

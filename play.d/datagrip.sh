#!/bin/sh

PKGNAME=datagrip
SUPPORTEDARCHES="x86_64 aarch64"
VERSION="$2"
DESCRIPTION="JetBrains DataGrip - A powerful cross-platform tool for relational and NoSQL databases"
DESCRIPTION_ru="JetBrains DataGrip - мощный кроссплатформенный инструмент для реляционных и NoSQL-баз данных"
URL="https://www.jetbrains.com/datagrip/"

. $(dirname $0)/common-jetbrains.sh

PKGURL="$(get_jetbrains_pkgurl DG datagrip)"

install_pkgurl

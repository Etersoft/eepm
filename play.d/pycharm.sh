#!/bin/sh

PKGNAME=pycharm
SUPPORTEDARCHES="x86_64 aarch64"
VERSION="$2"
DESCRIPTION="JetBrains PyCharm — The Python IDE for Professional Developers"
DESCRIPTION_ru="JetBrains PyCharm - IDE для Python для профессиональных разработчиков"
URL="https://www.jetbrains.com/ru-ru/pycharm/"

. $(dirname $0)/common-jetbrains.sh

PKGURL="$(get_jetbrains_pkgurl PCP python)"

install_pkgurl

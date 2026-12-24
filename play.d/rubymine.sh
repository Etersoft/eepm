#!/bin/sh

PKGNAME=RubyMine
SUPPORTEDARCHES="x86_64 aarch64"
VERSION="$2"
DESCRIPTION="JetBrains RubyMine — IDE for Ruby and Rails developers"
DESCRIPTION_ru="JetBrains RubyMine - IDE для разработчиков на Ruby и Rails"
URL="https://www.jetbrains.com/ruby/"

. $(dirname $0)/common-jetbrains.sh

PKGURL="$(get_jetbrains_pkgurl RM ruby)"

install_pkgurl

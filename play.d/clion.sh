#!/bin/sh

PKGNAME=CLion
SUPPORTEDARCHES="x86_64 aarch64"
VERSION="$2"
DESCRIPTION="JetBrains CLion - A cross-platform IDE for C and C++ from the official site"
DESCRIPTION_ru="JetBrains CLion - кроссплатформенная IDE для C и C++ с официального сайта"
URL="https://www.jetbrains.com/clion/"

. $(dirname $0)/common-jetbrains.sh

PKGURL="$(get_jetbrains_pkgurl CL cpp)"

install_pkgurl

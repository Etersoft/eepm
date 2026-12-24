#!/bin/sh

PKGNAME=PrismLauncher
SUPPORTEDARCHES="x86_64"
VERSION="$2"
DESCRIPTION='Minecraft launcher with the ability to manage multiple instances'
DESCRIPTION_ru="Лаунчер Minecraft с возможностью управления несколькими экземплярами"
URL="https://github.com/PrismLauncher/PrismLauncher"

. $(dirname $0)/common.sh

arch=x86_64
if [ "$VERSION" = "*" ] ; then
    PKGURL=$(get_github_url "https://github.com/PrismLauncher/PrismLauncher" "PrismLauncher-Linux-${arch}.AppImage")
else
    PKGURL="https://github.com/PrismLauncher/PrismLauncher/releases/download/$VERSION/PrismLauncher-Linux-${arch}.AppImage"
fi

install_pkgurl

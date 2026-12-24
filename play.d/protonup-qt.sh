#!/bin/sh

PKGNAME=ProtonUp-Qt
SUPPORTEDARCHES="x86_64"
VERSION="$2"
DESCRIPTION='Install and manage GE-Proton and Luxtorpeda for Steam and Wine-GE for Lutris with this graphical user interface'
DESCRIPTION_ru="Графический интерфейс для установки и управления GE-Proton и Luxtorpeda для Steam и Wine-GE для Lutris"
URL="https://github.com/DavidoTek/ProtonUp-Qt"

. $(dirname $0)/common.sh

if [ "$VERSION" = "*" ] ; then
    PKGURL=$(eget --list --latest https://github.com/DavidoTek/ProtonUp-Qt/releases "$PKGNAME-$VERSION-x86_64.AppImage")
else
    PKGURL="https://github.com/DavidoTek/ProtonUp-Qt/releases/download/v${VERSION}/$PKGNAME-$VERSION-x86_64.AppImage"
fi

# Ubuntu 24.04's 7-Zip cannot extract this AppImage.
epm assure unsquashfs squashfs-tools || fatal

install_pkgurl


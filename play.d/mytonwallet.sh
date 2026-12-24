#!/bin/sh

PKGNAME=MyTonWallet
SUPPORTEDARCHES="x86_64"
VERSION="$2"
DESCRIPTION="MyTonWallet from the official site"
DESCRIPTION_ru="MyTonWallet с официального сайта"
URL="https://mytonwallet.app/"

. $(dirname $0)/common.sh

PKGURL=$(eget --list --latest https://github.com/mytonwalletorg/mytonwallet/releases "MyTonWallet-x86_64.AppImage")

install_pkgurl

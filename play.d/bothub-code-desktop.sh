#!/bin/sh

PKGNAME=bothub-code
SUPPORTEDARCHES="x86_64"
VERSION="$2"
DESCRIPTION="BotHub Code desktop client"
DESCRIPTION_ru="Настольный клиент BotHub Code"
URL="https://github.com/bothubcode/Code"

. "$(dirname "$0")/common.sh"

if [ "$VERSION" = "*" ] ; then
    VERSION=$(get_github_tag "$URL") || exit 1
fi

# The upstream RPM uses stripped cpio (07070X), unsupported by alien.
PKGURL="$URL/releases/download/v$VERSION/bothub-code-desktop-linux-amd64.deb"
install_pkgurl

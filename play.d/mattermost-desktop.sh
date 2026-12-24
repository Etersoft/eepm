#!/bin/sh

PKGNAME=mattermost-desktop
SUPPORTEDARCHES="x86_64 aarch64"
VERSION="$2"
DESCRIPTION="Mattermost Desktop application for Linux from the official site"
DESCRIPTION_ru="Настольное приложение Mattermost для Linux с официального сайта"
URL="https://mattermost.com/"

. $(dirname $0)/common.sh

arch="$(epm print info --debian-arch)"

# RELEASE is unknown for explicit version (epm play mattermost-desktop=6.3.2)
if [ "$VERSION" = "*" ] || [ "$RELEASE" = "*" ] ; then
    PKGURL=$(get_github_url "https://github.com/mattermost/desktop/" "$(epm print constructname $PKGNAME "$VERSION-*" $arch "deb")")
else
    PKGURL="https://github.com/mattermost/desktop/releases/download/v${VERSION}/$(epm print constructname $PKGNAME "${VERSION}-${RELEASE}" $arch "deb")"
fi

install_pkgurl


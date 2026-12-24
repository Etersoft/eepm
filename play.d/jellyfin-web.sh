#!/bin/sh

PKGNAME=jellyfin-web
SUPPORTEDARCHES="x86_64 aarch64"
VERSION="$2"
DESCRIPTION="Web client for Jellyfin."
DESCRIPTION_ru="Веб-клиент для Jellyfin"
URL="https://jellyfin.org/"

. $(dirname $0)/common.sh

warn_version_is_not_supported

arch=$(epm print info -a)

PKGURL=$(eget --list --latest "https://download1.rpmfusion.org/free/fedora/updates/43/$arch/j/" "jellyfin-web-$VERSION-*.noarch.rpm")

install_pkgurl

#!/bin/sh

PKGNAME=libxml2_16
SUPPORTEDARCHES="x86_64 aarch64"
VERSION="$2"
DESCRIPTION='libxml2.so.16 runtime library for applications such as Orion'
DESCRIPTION_ru="Библиотека времени выполнения libxml2.so.16 для приложений, таких как Orion"
URL="https://gitlab.gnome.org/GNOME/libxml2"

scriptdir=$(dirname "$0")
. "$scriptdir/common.sh"

# Sisyphus provides versioned symbols that the older GNOME build cannot
# replace. An EPM repack would take precedence due to its higher epoch.
if [ "$(epm print info -e)" = "ALTLinux/Sisyphus" ] ; then
    [ -z "$print_url" ] || print_url_not_supported
    epm install "$PKGNAME"
    exit $?
fi

warn_version_is_not_supported

# GNOME's libxml2 is built with ICU support.
if can_install_play_dependency "$1" && [ ! -e /usr/lib64/libicuuc.so.77 ] && [ ! -e /usr/lib/libicuuc.so.77 ] ; then
    epm play libicu77 || fatal "Can't install libicu77 (needed for libxml2.so.16)"
fi

# The pack recipe uses this repository descriptor and its signing key to fetch
# just libxml2 from the runtime, without installing Flatpak or the whole runtime.
PKGURL="https://dl.flathub.org/repo/flathub.flatpakrepo"
install_pack_pkgurl

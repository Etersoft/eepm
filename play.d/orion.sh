#!/bin/sh

PKGNAME=orion
SUPPORTEDARCHES="x86_64 aarch64"
VERSION="$2"
DESCRIPTION='Orion Web Browser by DoublOne Studios (Linux beta, WebKitGTK/GTK4)'
DESCRIPTION_ru="Orion Web Browser от DoublOne Studios (бета-версия для Linux, WebKitGTK/GTK4)"
URL="https://github.com/DoublOne-Studios/orion-linux"

. $(dirname $0)/common.sh

warn_version_is_not_supported

epm assure ostree || fatal

arch="$(epm print info -a)"

PKGURL="$(get_github_url "$URL" "orion-linux-$arch.flatpak")"
[ -n "$PKGURL" ] || fatal "Can't find Orion Flatpak bundle for $arch"

install_pack_pkgurl

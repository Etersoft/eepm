#!/bin/sh

PKGNAME=portprotonqt
SUPPORTEDARCHES="x86_64"
VERSION="$2"
RELEASE="$3"
DESCRIPTION="Modern GUI for managing and launching games from PortProton and Steam"
DESCRIPTION_ru="Современный графический интерфейс для управления и запуска игр PortProton и Steam"
URL="https://git.linux-gaming.ru/Linux-Gaming/PortProtonQt"

scriptdir=$(dirname "$0")
. "$scriptdir/common.sh"

if [ "$PKGFORMAT" = "deb" ] ; then
    PKGURL="$(get_gitea_url "$URL" "${PKGNAME}_${VERSION}_amd64.deb")"
else
    # The catalog retains the RPM dist tag (e.g. 1.fc43). Only bare build
    # numbers and the latest-release glob need the default Fedora suffix.
    case "$RELEASE" in
        *.fc[0-9]*) ;;
        *) RELEASE="$RELEASE.fc43" ;;
    esac
    PKGURL="$(get_gitea_url "$URL" "${PKGNAME}-${VERSION}-${RELEASE}.x86_64.rpm")"
fi

install_pkgurl

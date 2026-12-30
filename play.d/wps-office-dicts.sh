#!/bin/sh

PKGNAME=wps-office-dicts
SUPPORTEDARCHES="x86_64"
DESCRIPTION="Spellcheck dictionaries for WPS Office"
DESCRIPTION_ru="Словари проверки орфографии для WPS Office"
URL="https://github.com/slackalaxy/wps-office-dicts"
VERSION="$2"

scriptdir=$(dirname "$0")
. "$scriptdir/common.sh"

if [ "$VERSION" = "*" ]; then
	VERSION="$(get_github_tag "https://github.com/slackalaxy/wps-office-dicts/")"
fi
[ -n "$VERSION" ] || fatal "Can't determine the WPS Office dictionaries version."
PKGURL="https://github.com/slackalaxy/wps-office-dicts/archive/refs/tags/${VERSION}.zip"

# WPS Office is supplied by another play recipe, not by the system repository.
if can_install_play_dependency "$1" && ! epm status --installed wps-office ; then
    epm play wps-office || fatal "Can't install WPS Office for the dictionaries."
fi

install_pack_pkgurl "$VERSION"

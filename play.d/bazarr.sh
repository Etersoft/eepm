#!/bin/sh

PKGNAME=bazarr
SUPPORTEDARCHES="x86_64 aarch64 armhf"
VERSION="$2"
DESCRIPTION="Bazarr subtitle manager for Sonarr and Radarr"
DESCRIPTION_ru="Bazarr - менеджер субтитров для Sonarr и Radarr"
URL="https://github.com/morpheus65535/bazarr"

. $(dirname $0)/common.sh

if [ "$VERSION" = "*" ] ; then
    release_url="$(eget --get-real-url "$URL/releases/latest")"
    case "$release_url" in
        "$URL"/releases/tag/v[0-9]*)
            VERSION="${release_url##*/v}"
            ;;
        *)
            PKGURL="$(get_github_url "$URL" "bazarr.zip")"
            ;;
    esac
fi

if [ "$VERSION" != "*" ] ; then
    PKGURL="$URL/releases/download/v${VERSION}/bazarr.zip"
fi

install_pack_pkgurl

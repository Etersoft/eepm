#!/bin/sh

PKGNAME=FluxCast
SUPPORTEDARCHES="x86_64"
VERSION="$2"
DESCRIPTION="FluxCast streams your Linux desktop to a Smart TV"
DESCRIPTION_ru="FluxCast транслирует рабочий стол Linux на Smart TV"
URL="https://github.com/IlyaP358/fluxcast"

. $(dirname $0)/common.sh

if [ "$VERSION" = "*" ] ; then
    release_url="$(eget --get-real-url "$URL/releases/latest")"
    case "$release_url" in
        "$URL"/releases/tag/v[0-9]*) VERSION="${release_url##*/v}" ;;
        *) VERSION="$(get_github_tag "$URL")" ;;
    esac
    [ -n "$VERSION" ] || fatal "Can't get FluxCast version"
fi

release_url="$URL/releases/download/v$VERSION"
PKGURL="$release_url/FluxCast-$VERSION-x86_64.AppImage"

if [ "$PKGFORMAT" = "deb" ] ; then
    codename="$(epm print info --repo-name)"
    case "$codename" in
        bookworm|trixie|noble|resolute)
            deb_url="$release_url/fluxcast_$VERSION.${codename}_amd64.deb"
            # Older releases only provided an AppImage.
            if eget --check-url "$deb_url" ; then
                PKGURL="$deb_url"
            fi
            ;;
    esac
fi

install_pkgurl

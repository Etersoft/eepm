#!/bin/sh

PKGNAME=Bettbox
SUPPORTEDARCHES="x86_64 aarch64"
VERSION="$2"
RELEASE="$3"
DESCRIPTION="Bettbox - a Mihomo client for network debugging and rule-based traffic routing"
DESCRIPTION_ru="Bettbox - клиент Mihomo для отладки сети и маршрутизации трафика по правилам"
URL="https://github.com/appshubcc/Bettbox"

. $(dirname $0)/common.sh

VERSION="${VERSION%%+*}"

arch="$(epm print info --debian-arch)"

# Upstream only publishes RPMs for amd64.
case "$arch-$(epm print info -p)" in
    amd64-rpm)
        pkgtype=rpm
        ;;
    *)
        pkgtype=deb
        ;;
esac

file="Bettbox-$VERSION-linux-$arch-standard.$pkgtype"

if [ "$VERSION" = "*" ] ; then
    PKGURL=$(get_github_url "$URL" "$file")
else
    tag="v$VERSION"
    # Prerelease suffixes appear only in the GitHub tag.
    case "$RELEASE" in
        pre[0-9]*) tag="$tag-$RELEASE" ;;
    esac
    PKGURL="$URL/releases/download/$tag/$file"
fi

install_pkgurl

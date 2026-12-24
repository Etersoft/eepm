#!/bin/sh

PKGNAME=mailcraft
SUPPORTEDARCHES="x86_64 aarch64"
VERSION="$2"
DESCRIPTION="Email, calendar, contacts and tasks"
DESCRIPTION_ru="Почта, календарь, контакты и задачи"
URL="https://github.com/UCSLabs/mailcraft"

. $(dirname "$0")/common.sh

arch="$(epm print info -a)"
case "$(epm print info -p)" in
    rpm) pkgtype=rpm ;;
    *)   pkgtype=deb ;;
esac

if [ "$VERSION" = "*" ] ; then
    PKGURL=$(get_github_url "$URL" "$PKGNAME-*-linux-$arch.$pkgtype")
else
    PKGURL="$URL/releases/download/v$VERSION/$PKGNAME-$VERSION-linux-$arch.$pkgtype"
fi

install_pkgurl

#!/bin/sh

PKGNAME=figcraft
SUPPORTEDARCHES="x86_64 aarch64"
VERSION="$2"
DESCRIPTION='Interface design and prototyping tool'
DESCRIPTION_ru="Инструмент проектирования интерфейсов и прототипирования"
URL="https://github.com/storytold/figcraft"

. $(dirname $0)/common.sh

arch="$(epm print info -a)"
case "$(epm print info -p)" in
    rpm)
        pkgtype=rpm
        ;;
    *)
        pkgtype=deb
        ;;
esac

if [ "$VERSION" = "*" ] ; then
    PKGURL=$(get_github_url "$URL" "$PKGNAME-*-linux-$arch.$pkgtype")
else
    PKGURL="$URL/releases/download/v$VERSION/$PKGNAME-$VERSION-linux-$arch.$pkgtype"
fi

install_pkgurl

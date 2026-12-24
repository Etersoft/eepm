#!/bin/sh

PKGNAME=orca-ide
SUPPORTEDARCHES="x86_64 aarch64"
VERSION="$2"
DESCRIPTION="Orca IDE for running coding agents in parallel"
URL="https://github.com/stablyai/orca"

. $(dirname $0)/common.sh

case "$(epm print info -p)" in
    rpm)
        arch="$(epm print info --distro-arch)"
        file="$PKGNAME-$VERSION.$arch.rpm"
        ;;
    *)
        arch="$(epm print info --debian-arch)"
        file="${PKGNAME}_${VERSION}_${arch}.deb"
        ;;
esac

if [ "$VERSION" = "*" ] ; then
    PKGURL=$(get_github_url "$URL" "$file")
else
    PKGURL="$URL/releases/download/v$VERSION/$file"
fi

install_pkgurl

#!/bin/sh

PKGNAME=vtcode
SUPPORTEDARCHES="x86_64 aarch64"
VERSION="$2"
DESCRIPTION="VT Code - open-source Rust terminal coding agent"
DESCRIPTION_ru="VT Code - открытый терминальный агент для программирования на Rust"
URL="https://github.com/vinhnx/VTCode"

. $(dirname $0)/common.sh

arch="$(epm print info -a)"
libc=gnu
if ! is_glibc_enough 2.39 ; then
    # Upstream provides a static musl build only for x86_64.
    [ "$arch" = "x86_64" ] || fatal "glibc 2.39 or above is required for $PKGNAME on $arch."
    libc=musl
fi

if [ "$VERSION" = "*" ] ; then
    # the leading slash skips compat-vtcode-*.tar.gz.compat
    PKGURL="$(get_github_url "$URL/" "/vtcode-[0-9]*-$arch-unknown-linux-$libc.tar.gz$")"
else
    PKGURL="$URL/releases/download/$VERSION/vtcode-$VERSION-$arch-unknown-linux-$libc.tar.gz"
fi

install_pack_pkgurl

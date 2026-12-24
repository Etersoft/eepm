#!/bin/sh

PKGNAME=aws
SUPPORTEDARCHES="x86_64 aarch64"
VERSION="$2"
DESCRIPTION="AWS Command Line Interface v2"
DESCRIPTION_ru="AWS Command Line Interface v2"
URL="https://aws.amazon.com/cli/"

. $(dirname $0)/common.sh

BASEURL="https://awscli.amazonaws.com"

if [ "$VERSION" = "*" ] ; then
    VERSION="$(fetch_url "$BASEURL/v2/version.txt")" || fatal "Can't get latest AWS CLI version"
fi

ARCH="$(epm print info -a)"
PKGURL="$BASEURL/awscli-exe-linux-$ARCH-$VERSION.zip"
install_pack_pkgurl "$VERSION"

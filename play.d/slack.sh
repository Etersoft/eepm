#!/bin/sh

PKGNAME=slack
SUPPORTEDARCHES="x86_64"
VERSION="$2"
DESCRIPTION='Slack from the official site'
DESCRIPTION_ru="Slack с официального сайта"
URL="https://slack.com"

. $(dirname $0)/common.sh

arch=x86_64
pkgtype=rpm

# https://downloads.slack-edge.com/desktop-releases/linux/x64/4.37.94/slack-4.37.94-0.1.el8.x86_64.rpm
mask="$(epm print constructname $PKGNAME "$VERSION-[.09]*" $arch $pkgtype)"
PKGURL="$(eget --list --latest "https://slack.com/downloads/instructions/linux?ddl=1&build=rpm" "$mask")"

install_pkgurl

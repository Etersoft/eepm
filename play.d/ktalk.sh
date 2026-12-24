#!/bin/sh

PKGNAME=ktalk
SUPPORTEDARCHES="x86_64"
VERSION="$2"
DESCRIPTION="Kontur.Talk (ktalk) from the official site"
DESCRIPTION_ru="Контур.Толк (ktalk) с официального сайта"
URL="https://kontur.ru/talk"

. $(dirname $0)/common.sh

warn_version_is_not_supported

PKGURL="https://app.ktalk.ru/system/dist/download/linux"

# curl can't get filename: https://github.com/curl/curl/issues/8461
epm assure wget || fatal
export EGET_BACKEND=wget

install_pack_pkgurl

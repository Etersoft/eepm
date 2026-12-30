#!/bin/sh

PKGNAME="twindesk-fullkvm twindesk"
SUPPORTEDARCHES="x86_64 aarch64"
VERSION="$2"
DESCRIPTION="TwinDesk - connect computers and smartphones to share screens, files, clipboard, notifications, mouse and keyboard"
DESCRIPTION_ru="TwinDesk — объединение компьютеров и смартфонов для совместного использования экранов, файлов, буфера обмена, уведомлений, мыши и клавиатуры"
URL="https://github.com/InukaAsith/TwinDesk"

. $(dirname $0)/common.sh

export EPM_REPACK_SCRIPT=twindesk

arch="$(epm print info --debian-arch)"
PKGURL="$(get_github_url "$URL" "TwinDesk-FullKVM-$VERSION-$arch.deb")"

install_pkgurl

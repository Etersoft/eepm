#!/bin/sh

PKGNAME=kyocera-sane
SUPPORTEDARCHES="x86_64"
VERSION="$2"
DESCRIPTION="Kyocera sane scanner support package"
DESCRIPTION_ru="Пакет поддержки сканеров Kyocera SANE"
URL="https://www.kyoceradocumentsolutions.eu/en/support/downloads.name-L2V1L2VuL21mcC9FQ09TWVNNNjIzMENJRE4=.html"

. $(dirname $0)/common.sh

warn_version_is_not_supported

PKGURL="https://www.kyoceradocumentsolutions.eu/content/dam/download-center-cf/eu/drivers/all/SANE_Driver_zip.download.zip"

install_pack_pkgurl

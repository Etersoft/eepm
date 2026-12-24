#!/bin/sh

PKGNAME=cnrdrvcups-ufr2lt-uk
SUPPORTEDARCHES="x86_64 x86 aarch64"
VERSION="$2"
DESCRIPTION="Canon UFR II LT Printer Driver for Linux from the official site"
DESCRIPTION_ru="Драйвер принтера Canon UFR II LT для Linux с официального сайта"
URL="https://www.canon-europe.com/support/consumer/products/printers/"

. $(dirname $0)/common.sh

warn_version_is_not_supported

PKGURL="https://gdlp01.c-wss.com/gds/0/0100005950/11/linux-UFRIILT-drv-v510-m17n.tar.gz"

install_pack_pkgurl

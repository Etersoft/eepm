#!/bin/sh

PKGNAME=epson-inkjet-printer-201401w
SUPPORTEDARCHES="x86_64"
VERSION="$2"
DESCRIPTION="Epson Inkjet Printer Driver for L130, L132, L220, L222, L310, L312, L360, L362, L365, L366, L455, L456"
DESCRIPTION_ru="Драйвер струйных принтеров Epson L130, L132, L220, L222, L310, L312, L360, L362, L365, L366, L455 и L456"
URL="https://download-center.epson.com/"

. $(dirname $0)/common.sh

warn_version_is_not_supported

# download-center.epson.com denies direct downloads, use the copy of the official package
VERSION="1.0.2"
PKGURL="https://archive.org/download/$PKGNAME-$VERSION-1.x86_64/$PKGNAME-$VERSION-1.x86_64.rpm"

install_pkgurl || exit

echo
echo "Note: select 'Epson ... Series - epson-inkjet-printer' model when adding the printer in CUPS"

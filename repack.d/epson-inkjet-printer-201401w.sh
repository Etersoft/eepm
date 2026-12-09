#!/bin/sh -x
# It will run with two args: buildroot spec
BUILDROOT="$1"
SPEC="$2"
PKGNAME="$3"

. $(dirname $0)/common.sh

# Epson Inkjet Printer Driver (epson-inkjet-printer-*): CUPS filter in /opt/$PKGNAME
# The original postinstall script links PPD dir to /usr/share/ppd, do it in the package

[ -d "$BUILDROOT/opt/$PKGNAME/ppds" ] || fatal "Missed /opt/$PKGNAME/ppds"

mkdir -p "$BUILDROOT/usr/share/ppd"
ln -s "/opt/$PKGNAME/ppds" "$BUILDROOT/usr/share/ppd/$PKGNAME" || fatal
pack_file "/usr/share/ppd/$PKGNAME"

add_libs_requires

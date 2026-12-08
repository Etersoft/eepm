#!/bin/sh -x

# It will be run with two args: buildroot spec
BUILDROOT="$1"
SPEC="$2"

PRODUCT=sejda-desktop
PRODUCTDIR=/opt/$PRODUCT

. $(dirname $0)/common.sh

add_bin_link_command

fix_desktop_file
fix_desktop_file /opt/sejda-desktop/icon.svg $PRODUCT
subst '/^Path=/d' $BUILDROOT/usr/share/applications/$PRODUCT.desktop

add_electron_deps

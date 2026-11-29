#!/bin/sh -x

# It will be run with two args: buildroot spec
BUILDROOT="$1"
SPEC="$2"

PRODUCT=Tonkeeper
PRODUCTCUR=tonkeeper
PRODUCTDIR=/opt/$PRODUCT

. $(dirname $0)/common-chromium-browser.sh

# Keep the existing RPM package name when repacking the lowercase DEB.
subst "s|^Name:.*|Name: $PRODUCT|" "$SPEC"

move_to_opt "/usr/lib/$PRODUCTCUR" "/usr/lib/$PRODUCT" "/opt/$PRODUCT"

remove_file /usr/bin/$PRODUCT
add_bin_link_command $PRODUCT
add_bin_link_command $PRODUCTCUR $PRODUCT
fix_desktop_file /usr/bin/$PRODUCT

add_electron_deps


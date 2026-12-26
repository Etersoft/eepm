#!/bin/sh -x

# It will be run with two args: buildroot spec
BUILDROOT="$1"
SPEC="$2"
PRODUCT=Bettbox

. $(dirname $0)/common.sh

# Only the bundled libdartjni.so links to libjvm.so.
ignore_lib_requires 'libjvm.so()(64bit)'

# The DEB creates this link in postinst, which alien skips.
if [ ! -L "$BUILDROOT/usr/bin/$PRODUCT" ] && [ ! -e "$BUILDROOT/usr/bin/$PRODUCT" ] ; then
    add_bin_link_command "$PRODUCT" "/usr/share/$PRODUCT/$PRODUCT"
fi

# The upstream RPM omits the Network category present in the DEB.
desktop="$BUILDROOT/usr/share/applications/$PRODUCT.desktop"
if ! grep -q '^Categories=' "$desktop" ; then
    subst '/^\[Desktop Entry\]$/aCategories=Network;' "$desktop"
fi

#!/bin/sh -x

# It will be run with two args: buildroot spec
BUILDROOT="$1"
SPEC="$2"
PRODUCT=mtslink
PRODUCTDIR=/opt/LinkChats

. $(dirname $0)/common.sh

add_conflicts mts-link-desktop

# RPM cannot install the icon hardlinked to a file under /opt on another filesystem.
icon="$BUILDROOT/usr/share/icons/hicolor/512x512/apps/mtslink.png"
if [ -f "$icon" ] && [ "$icon" -ef "$BUILDROOT$PRODUCTDIR/resources/src/main/assets/icons/icon.png" ] ; then
    cp -p "$icon" "$icon.tmp" && mv -f "$icon.tmp" "$icon" || fatal
fi

add_bin_link_command
fix_desktop_file
install_file $PRODUCTDIR/resources/src/main/assets/icons/icon.png /usr/share/pixmaps/$PRODUCT.png
add_electron_deps

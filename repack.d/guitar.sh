#!/bin/sh -x

# It will be run with two args: buildroot spec
BUILDROOT="$1"
SPEC="$2"

. $(dirname $0)/common.sh

# Qt6 dependencies (system Qt, not bundled)
add_unirequires libQt6Core.so.6 libQt6Gui.so.6 libQt6Svg.so.6 libQt6Widgets.so.6 /usr/bin/git

if [ -f "$BUILDROOT/opt/guitar/bin/Guitar" ] ; then
    # The main executable links to Qt Network since 1.5.0.
    add_unirequires libQt6Network.so.6
    add_bin_link_command Guitar /opt/guitar/bin/Guitar
    add_bin_link_command guitar /opt/guitar/bin/Guitar
    exit
fi

install_file /usr/share/icons/guitar/Guitar.svg /usr/share/icons/hicolor/scalable/apps/Guitar.svg
remove_dir /usr/share/icons/guitar
fix_desktop_file /usr/bin/Guitar Guitar
fix_desktop_file /usr/share/icons/guitar/Guitar.svg Guitar
add_bin_link_command guitar /usr/bin/Guitar

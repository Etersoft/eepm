#!/bin/sh -x

# It will be run with two args: buildroot spec
BUILDROOT="$1"
SPEC="$2"

. $(dirname $0)/common-chromium-browser.sh

# snap leftovers: unused by the app, but these old libraries hide system ones from the soname scanner
remove_dir $PRODUCTDIR/lib
remove_dir $PRODUCTDIR/usr
for i in command.sh desktop-common.sh desktop-gnome-specific.sh desktop-init.sh libpng16.so.16 libz.so.1 ; do
    remove_file $PRODUCTDIR/$i
done

add_bin_link_command

fix_desktop_file

add_electron_deps

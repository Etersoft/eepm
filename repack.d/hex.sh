#!/bin/sh -x

BUILDROOT="$1"
SPEC="$2"

. $(dirname $0)/common.sh

fix_desktop_file /usr/bin/$PRODUCT

# Libraries loaded at runtime and missed by the ELF scanner.
add_unirequires libxkbcommon-x11.so.0 libX11.so.6 libxcb.so.1
add_unirequires libXcursor.so.1 libXi.so.6 libwayland-client.so.0
add_unirequires wl-clipboard

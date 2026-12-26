#!/bin/sh -x

BUILDROOT="$1"
SPEC="$2"

. $(dirname $0)/common-chromium-browser.sh

PRODUCTDIR=/opt/TwinDesk

add_bin_link_command
fix_desktop_file
add_electron_deps

add_unirequires /usr/bin/pkexec /usr/bin/pactl /usr/bin/openssl /usr/bin/wl-copy /usr/bin/wl-paste

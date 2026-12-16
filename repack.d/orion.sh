#!/bin/sh

BUILDROOT="$1"
SPEC="$2"
PRODUCT=orion

. $(dirname $0)/common.sh

# WebKit loads GLES with dlopen, so ELF dependency scanning cannot see it.
add_unirequires libGLESv2.so.2
# WebKit invokes these sandbox helpers by path rather than linking to them.
add_requires bubblewrap xdg-dbus-proxy

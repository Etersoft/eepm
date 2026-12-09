#!/bin/sh

TAR="$1"
RETURNTARNAME="$2"

. $(dirname $0)/common.sh

# XP-Pen download server may serve the .deb without an extension
# (e.g. XPPenLinux-4.0.21_260916), so give it the right one
case "$TAR" in
    *.deb)
        return_tar "$TAR"
        ;;
    *)
        PKG="$(basename "$TAR").deb"
        cp "$TAR" "$PKG" || fatal
        return_tar "$PKG"
        ;;
esac

#!/bin/sh -x

# It will be run with two args: buildroot spec
BUILDROOT="$1"
SPEC="$2"

PRODUCT=waywallen-kde
KDE_EXTENSION_ID=org.waywallen.kde

. $(dirname $0)/common.sh

SOURCE_DIR="$(find "$BUILDROOT" -mindepth 1 -maxdepth 1 -type d -name 'waywallen-kde-*' -print -quit)"
[ -n "$SOURCE_DIR" ] || fatal "Can't find unpacked Waywallen KDE integration"
[ -f "$SOURCE_DIR/metadata.json" ] || fatal "Waywallen KDE integration has no metadata.json"

SOURCE_DIR="${SOURCE_DIR#$BUILDROOT/}"
move_dir "/$SOURCE_DIR" "/usr/share/plasma/wallpapers/$KDE_EXTENSION_ID"

# The standalone extension uses system Qt; reqstop hides libQt6 dependencies.
add_unirequires libQt6Core.so.6 libQt6DBus.so.6 libQt6Gui.so.6 libQt6Qml.so.6 libQt6Quick.so.6
add_requires waywallen

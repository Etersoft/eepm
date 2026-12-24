#!/bin/sh -x

# It will be run with two args: buildroot spec
BUILDROOT="$1"
SPEC="$2"

PRODUCT=waywallen-kde
KDE_EXTENSION_ID=org.waywallen.kde

. $(dirname $0)/common.sh

METADATA_FILE="$(find "$BUILDROOT" -mindepth 1 -maxdepth 2 -type f -name metadata.json -print -quit)"
[ -n "$METADATA_FILE" ] || fatal "Can't find unpacked Waywallen KDE integration"
SOURCE_DIR="$(dirname "$METADATA_FILE")"
[ "$SOURCE_DIR" != "$BUILDROOT" ] || fatal "Waywallen KDE integration archive has no top-level directory"

SOURCE_DIR="${SOURCE_DIR#"$BUILDROOT"}"
move_dir "$SOURCE_DIR" "/usr/share/plasma/wallpapers/$KDE_EXTENSION_ID"

# The standalone extension uses system Qt; reqstop hides libQt6 dependencies.
add_unirequires libQt6Core.so.6 libQt6DBus.so.6 libQt6Gui.so.6 libQt6Qml.so.6 libQt6Quick.so.6
add_requires waywallen

#!/bin/sh -x

# It will be run with two args: buildroot spec
BUILDROOT="$1"
SPEC="$2"

PRODUCT=waywallen-gnome
GNOME_EXTENSION_ID=org.waywallen.gnome@waywallen.io

. $(dirname $0)/common.sh

SOURCE_DIR="$(find "$BUILDROOT" -mindepth 1 -maxdepth 1 -type d -name 'waywallen-gnome-*' -print -quit)"
[ -n "$SOURCE_DIR" ] || fatal "Can't find unpacked Waywallen GNOME integration"
[ -f "$SOURCE_DIR/metadata.json" ] || fatal "Waywallen GNOME integration has no metadata.json"
grep -q "\"uuid\":[[:space:]]*\"$GNOME_EXTENSION_ID\"" "$SOURCE_DIR/metadata.json" || \
    fatal "Waywallen GNOME integration has unexpected UUID"

SOURCE_DIR="${SOURCE_DIR#$BUILDROOT/}"
move_dir "/$SOURCE_DIR" "/usr/share/gnome-shell/extensions/$GNOME_EXTENSION_ID"

add_requires waywallen

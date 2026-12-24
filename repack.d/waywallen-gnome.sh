#!/bin/sh -x

# It will be run with two args: buildroot spec
BUILDROOT="$1"
SPEC="$2"

PRODUCT=waywallen-gnome
GNOME_EXTENSION_ID=org.waywallen.gnome@waywallen.io

. $(dirname $0)/common.sh

METADATA_FILE="$(find "$BUILDROOT" -mindepth 1 -maxdepth 2 -type f -name metadata.json -print -quit)"
[ -n "$METADATA_FILE" ] || fatal "Waywallen GNOME integration has no metadata.json"
grep -q "\"uuid\":[[:space:]]*\"$GNOME_EXTENSION_ID\"" "$METADATA_FILE" || \
    fatal "Waywallen GNOME integration has unexpected UUID"

TARGET_DIR="/usr/share/gnome-shell/extensions/$GNOME_EXTENSION_ID"
SOURCE_DIR="$(dirname "$METADATA_FILE")"
if [ "$SOURCE_DIR" != "$BUILDROOT" ] ; then
    SOURCE_DIR="${SOURCE_DIR#"$BUILDROOT"}"
    move_dir "$SOURCE_DIR" "$TARGET_DIR"
else
    # Some archive converters unpack the flat GNOME archive directly into buildroot.
    set -- "$BUILDROOT"/*
    mkdir -p "$BUILDROOT$TARGET_DIR"
    mv "$@" "$BUILDROOT$TARGET_DIR/" || fatal "Can't move unpacked Waywallen GNOME integration"
    subst "s|^\\(%dir[[:space:]]*\\)\\?\"\\(/.*\\)\"$|\\1\"$TARGET_DIR\\2\"|" "$SPEC"
    pack_dir "$TARGET_DIR"
fi

add_requires waywallen

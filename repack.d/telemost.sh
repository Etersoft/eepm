#!/bin/sh

BUILDROOT="$1"
SPEC="$2"
PRODUCT=telemost
PRODUCTDIR=/opt/$PRODUCT

scriptdir="$(dirname "$0")"
. "$scriptdir/common.sh"

# The Wine package owns yandex-telemost.desktop and its 256x256 icon.
move_file /usr/share/applications/yandex-telemost.desktop /usr/share/applications/telemost.desktop || fatal
subst 's| --no-sandbox||g' "$BUILDROOT/usr/share/applications/telemost.desktop"
subst '2iexport TELEMOST_DESKTOP_ID=telemost.desktop TELEMOST_LAUNCHER=/usr/bin/telemost' "$BUILDROOT/usr/bin/telemost"

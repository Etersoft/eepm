#!/bin/sh

TAR="$1"
RETURNTARNAME="$2"

scriptdir="$(dirname "$0")"
. "$scriptdir/common.sh"

# Keep the package and launcher separate from the Wine-based yandex-telemost.
filename="$(basename "$TAR" .appimage)"
image="telemost-${filename#Yandex-Telemost-}.AppImage"
mv "$TAR" "$image" || fatal "Can't rename Telemost AppImage"
return_tar "$image"

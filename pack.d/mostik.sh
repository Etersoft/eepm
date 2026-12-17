#!/bin/sh

TAR="$1"
RETURNTARNAME="$2"
VERSION="$3"

scriptdir="$(dirname "$0")"
. "$scriptdir/common.sh"

# Upstream uses the same filename for every release.
[ -n "$VERSION" ] || fatal "Missing Mostik version"
image="mostik-$VERSION.AppImage"
mv "$TAR" "$image" || fatal "Can't rename Mostik AppImage"
return_tar "$image"

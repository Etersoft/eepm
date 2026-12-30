#!/bin/sh

TAR="$1"
RETURNTARNAME="$2"
VERSION="$3"

scriptdir=$(dirname "$0")
. "$scriptdir/common.sh"

# Keep the package name of the previous DEB when switching to the AppImage.
[ -n "$VERSION" ] || fatal "Can't determine Lychee Slicer version"
PKGNAME="$PRODUCT-$VERSION.AppImage"
mv "$TAR" "$PKGNAME" || fatal
return_tar "$PKGNAME"

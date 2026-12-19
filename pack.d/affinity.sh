#!/bin/sh

TAR="$1"
RETURNTARNAME="$2"
VERSION="$3"

. $(dirname $0)/common.sh

if [ -z "$VERSION" ] ; then
    VERSION="$(basename "$TAR" | sed -n 's|^[Aa]ffinity-\(.*\)-x86_64\.[Aa]pp[Ii]mage$|\1|p')"
fi
[ -n "$VERSION" ] || fatal "Can't determine affinity version"

# generic-appimage derives the product name from the source filename.
PKGNAME="$PRODUCT-$VERSION.AppImage"
mv "$TAR" "$PKGNAME" || fatal "Can't rename Affinity AppImage"

cat <<EOF >"$PKGNAME.eepm.yaml"
name: $PRODUCT
version: $VERSION
upstream_file: $(basename "$TAR")
generic_repack: appimage
EOF

return_tar "$PKGNAME"

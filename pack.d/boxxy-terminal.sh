#!/bin/sh

TAR="$1"
RETURNTARNAME="$2"

. $(dirname $0)/common.sh

APP_ID=dev.boxxy.BoxxyTerminal
REF="app/$APP_ID/x86_64/stable"
REPO_URL="https://boxxy-dev.github.io/boxxy-flatpak-remote/repo"

[ -s "$TAR" ] || fatal "Missing Boxxy OSTree config"

a='' ostree --repo=.ostree-repo init --mode=bare-user-only || fatal "Can't init OSTree repository"
a='' ostree --repo=.ostree-repo remote add --no-gpg-verify boxxy "$REPO_URL" || fatal "Can't add Boxxy repository"
a='' ostree --repo=.ostree-repo pull boxxy "$REF" || fatal "Can't pull $REF"
commit=$(a='' ostree --repo=.ostree-repo rev-parse "$REF") || fatal "Can't resolve $REF"
a='' ostree --repo=.ostree-repo checkout --user-mode "$commit" app_checkout || fatal "Can't checkout $REF"

APP_DIR=app_checkout/files
METAINFO="$APP_DIR/share/metainfo/$APP_ID.metainfo.xml"
VERSION=$(sed -n 's/.*<release[[:space:]][^>]*version="\([0-9][0-9.]*\)".*/\1/p' "$METAINFO" | head -n1)
[ -n "$VERSION" ] || fatal "Can't read Boxxy version from $METAINFO"

RUNTIME=$(sed -n '/^\[Application\]$/,/^\[/s/^runtime=//p' app_checkout/metadata)
printf '%s\n' "$RUNTIME" | grep -Eq '^org\.gnome\.Platform/x86_64/[A-Za-z0-9._-]+$' || fatal "Unsupported Boxxy runtime: $RUNTIME"
RUNTIME_REF="runtime/$RUNTIME"
RUNTIME_LIBDIR=/files/lib/x86_64-linux-gnu
INSTALL_DIR=/opt/boxxy-terminal
PRIVATE_LIBDIR=$INSTALL_DIR/lib

epm assure patchelf || fatal "Can't install patchelf"
mkdir -p .flathub-repo ".$PRIVATE_LIBDIR" || fatal
eget --max-time=30 -O flathub.flatpakrepo https://dl.flathub.org/repo/flathub.flatpakrepo || fatal "Can't download Flathub descriptor"
prepare_flatpak_runtime .flathub-repo flathub.flatpakrepo "$RUNTIME_REF"
a='' ostree --repo=.flathub-repo pull --disable-static-deltas --http-header=User-Agent=curl \
    --subpath="$RUNTIME_LIBDIR/libc.so.6" --subpath="$RUNTIME_LIBDIR/libm.so.6" \
    --subpath="$RUNTIME_LIBDIR/ld-linux-x86-64.so.2" flathub "$FLATPAK_RUNTIME_COMMIT" || fatal "Can't pull glibc from $RUNTIME_REF"
for lib in libc.so.6 libm.so.6 ld-linux-x86-64.so.2 ; do
    a='' ostree --repo=.flathub-repo cat "$FLATPAK_RUNTIME_COMMIT" "$RUNTIME_LIBDIR/$lib" \
        > ".$PRIVATE_LIBDIR/$lib" || fatal "Can't extract $lib"
    chmod 755 ".$PRIVATE_LIBDIR/$lib" || fatal
done

install -Dm755 "$APP_DIR/bin/boxxy-terminal" ".$INSTALL_DIR/boxxy-terminal" || fatal
install -Dm755 "$APP_DIR/libexec/boxxy-agent" ".$INSTALL_DIR/boxxy-agent" || fatal
mkdir -p usr/bin || fatal
for exe in boxxy-terminal boxxy-agent ; do
    a='' patchelf --set-interpreter "$PRIVATE_LIBDIR/ld-linux-x86-64.so.2" \
        --set-rpath '$ORIGIN/lib' ".$INSTALL_DIR/$exe" || fatal "Can't configure private glibc for $exe"
    ln -s "$INSTALL_DIR/$exe" "usr/bin/$exe" || fatal
done

install -Dm644 "$APP_DIR/share/applications/$APP_ID.desktop" "usr/share/applications/$APP_ID.desktop" || fatal
install -Dm644 "$METAINFO" "usr/share/metainfo/$APP_ID.metainfo.xml" || fatal
mkdir -p usr/share/icons || fatal
cp -a "$APP_DIR/share/icons/." usr/share/icons/ || fatal

PKGNAME="$PRODUCT-$VERSION.tar"
erc pack "$PKGNAME" opt usr || fatal "Can't pack $PKGNAME"

cat <<EOF >"$PKGNAME.eepm.yaml" || fatal
name: $PRODUCT
version: $VERSION
group: Terminals
license: MIT and LGPL-2.1-or-later
url: https://boxxy.dev/
summary: Boxxy Terminal
description: A GTK terminal emulator.
EOF

return_tar "$PKGNAME"

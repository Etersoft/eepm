#!/bin/sh

# It will run with two args: buildroot spec
BUILDROOT="$1"
SPEC="$2"

PRODUCT=affinity
PRODUCTDIR=/opt/$PRODUCT

. $(dirname $0)/common.sh

# The AppImage manager creates ~/.local/share/applications/Affinity.desktop.
# Use the same desktop ID for the packaged entry so the user entry overrides it
# instead of showing a second Affinity launcher.
DESKTOPFILE=/usr/share/applications/affinity.desktop
mv "$BUILDROOT$DESKTOPFILE" "$BUILDROOT/usr/share/applications/Affinity.desktop" || fatal
subst "s|$DESKTOPFILE|/usr/share/applications/Affinity.desktop|" "$SPEC"

# Optional Wine modules reference libraries unavailable in some supported
# distributions and are not required by Affinity.
ignore_lib_requires \
    'libpcap.so.1()(64bit)' \
    'libavcodec.so.63()(64bit)' \
    'libavformat.so.63()(64bit)' \
    'libavutil.so.61()(64bit)'

# generic-appimage creates the launcher with APPDIR only. APPIMAGE is needed by
# the updater and desktop integration embedded in the image.
cat <<EOF | create_exec_file /usr/bin/$PRODUCT
#!/bin/sh
export APPDIR="$PRODUCTDIR"
export APPIMAGE="/usr/bin/$PRODUCT"
exec "$PRODUCTDIR/AppRun" "\$@"
EOF

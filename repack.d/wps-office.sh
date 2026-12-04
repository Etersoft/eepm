#!/bin/sh -x

# It will be run with two args: buildroot spec
BUILDROOT="$1"
SPEC="$2"
PRODUCTDIR=/opt/kingsoft/wps-office
PKGNAME=$(basename $0 .sh)

. $(dirname $0)/common.sh

#REQUIRES="fonts-ttf-liberation, fonts-ttf-dejavu"
if [ "$PKGNAME" = "wps-office-cn" ] ; then
    subst "s|^\(Name:.*\)$|Name: $PKGNAME|" $SPEC
    add_conflicts wps-office
    add_conflicts wpsoffice
    add_conflicts wpsoffice-cn
    add_provides "wps-office = %version"
else
    add_conflicts wps-office-cn
    add_conflicts wpsoffice-cn
fi

remove_dir /etc/cron.d
remove_dir /etc/logrotate.d
remove_dir /etc/xdg

# ALT bug 43751
remove_file /usr/share/desktop-directories/wps-office.directory

# ALT bug 45683
remove_file $PRODUCTDIR/office6/wpscloudsvr

# linked with missed libkappessframework.so()(64bit)
remove_file $PRODUCTDIR/office6/addons/pdfbatchcompression/libpdfbatchcompressionapp.so

# Drop optional AI plugins that depend on the unshipped libksailite.so.
remove_file "$PRODUCTDIR/office6/libksaiengine.so*"
remove_file "$PRODUCTDIR/office6/libksaitoolkits.so*"

# https://github.com/NixOS/nixpkgs/commit/da74ad3a905aa45ee6e4f8b4b69b56930195adcb
# Use system libjpeg
remove_file "$PRODUCTDIR/office6/libjpeg.so*"

# Unneeded installer and Peony integration are the only users of system Qt5.
remove_file "$PRODUCTDIR/office6/KPacketInstall"
remove_file "$PRODUCTDIR/office6/libpeony-wpsprint-menu-plugin.so"

# hack to fix bug somewhere in linking
ignore_lib_requires "libc++.so"

# Avoid dependencies on system Qt 4/5; WPS uses the bundled *_wpsqt variants.
remove_file $PRODUCTDIR/office6/librpcwpsapi.so
remove_file $PRODUCTDIR/office6/librpcwppapi.so
remove_file $PRODUCTDIR/office6/librpcetapi.so
remove_file $PRODUCTDIR/office6/librpcwpsapi_sysqt5.so
remove_file $PRODUCTDIR/office6/librpcwppapi_sysqt5.so
remove_file $PRODUCTDIR/office6/librpcetapi_sysqt5.so

# WPS Office provide libuof.so()(64bit) itself
ignore_lib_requires "libuof.so"

# Optional distribution-specific libraries
# libtiff.so.5 - required only by the bundled Qt TIFF imageformats plugin;
# Fedora 43 no longer provides this SONAME and WPS works without TIFF plugin support.
case $(epm print info -d) in
    Fedora)
        ignore_lib_requires 'libtiff.so.5*'
        ;;
esac

# The font watermark plugin depends on libmysqlclient.so.18.
remove_file "$PRODUCTDIR/office6/libFontWatermark.so"

# Drop obsolete UOF read/write shims; keep the bundled libuof.so itself.
remove_file "$PRODUCTDIR/office6/libetuofrw.so"
remove_file "$PRODUCTDIR/office6/libwppuofrw.so"
remove_file "$PRODUCTDIR/office6/libwpsuofrw.so"

# ошибка: Macro %20sequence not found
remove_file $PRODUCTDIR/office6/mui/zh_CN/resource/help/etrainbow/images/Ribbon/custom_%20sequence.gif
#remove_dir $PRODUCTDIR/office6/mui/zh_CN/resource/help/etrainbow/images

# Fix desktop file categories
fix_desktop_categories() {
    local file_pattern="$1"
    local categories="$2"
    local desktop_file="$BUILDROOT/usr/share/applications/$file_pattern"

    [ -f "$desktop_file" ] || return
    sed -i "s/^Categories=.*/Categories=$categories/" "$desktop_file"
}

# Apply category fixes to desktop files
fix_desktop_categories "wps-office-et.desktop" "Office;Spreadsheet;"
fix_desktop_categories "wps-office-wps.desktop" "Office;WordProcessor;"
fix_desktop_categories "wps-office-wpp.desktop" "Office;Presentation;"
fix_desktop_categories "wps-office-pdf.desktop" "Office;Viewer;"
fix_desktop_categories "wps-office-prometheus.desktop" "Office;"

# Fix double-click file opening issue
# This script configures WPS Office to handle file associations properly
# Required for compatibility with file managers and desktop environments
cat <<'EOF' | create_exec_file "$PRODUCTDIR/office6/init-wps-config.sh"
#!/bin/bash

CONFIG_DIR="$HOME/.config/Kingsoft"
CONFIG_FILE="$CONFIG_DIR/Office.conf"

# Add WPS Office configuration parameter if it doesn't exist
add_config_parameter() {
    local param_name="$1"
    
    if ! grep -q "wpsoffice\\\\Application%20Settings\\\\${param_name}=" "$CONFIG_FILE"; then
        echo "wpsoffice\\Application%20Settings\\${param_name}=prome_fushion" >> "$CONFIG_FILE"
    fi
}

if [ ! -f "$CONFIG_FILE" ]; then
    # Initialize configuration
    mkdir -p "$CONFIG_DIR"
    echo "[6.0]" > "$CONFIG_FILE"
fi

# Configure component modes for file association support
add_config_parameter "AppComponentMode"
add_config_parameter "AppComponentModeInstall"
EOF

for f in wps et wpp wpspdf; do
    bin_file="$BUILDROOT/usr/bin/$f"
    [ -f "$bin_file" ] || fatal "Missing $bin_file"
    # WPS bundles X11-only Qt, so under Wayland it uses XWayland. If
    # QT_IM_MODULE is unset or empty, derive it from XMODIFIERS (e.g. @im=fcitx).
    # This helps when Fcitx 5 is configured for Wayland but input does not
    # work in WPS. Unlike the +fcitx5xwayland variant of wps-office-repack,
    # this does not force fcitx or change GTK_IM_MODULE or SDL_IM_MODULE.
    # https://github.com/Rongronggg9/wps-office-repack/blob/main/src/fcitx5xwayland.sh
    sed -i -e '1a export QT_IM_MODULE="${QT_IM_MODULE:-${XMODIFIERS#@im=}}"' \
        -e '2i . /opt/kingsoft/wps-office/office6/init-wps-config.sh' "$bin_file" \
        || fatal "Failed to patch $bin_file"
done

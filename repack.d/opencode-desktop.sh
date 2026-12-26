#!/bin/sh -x

# It will be run with two args: buildroot spec
BUILDROOT="$1"
SPEC="$2"

PRODUCT=opencode-desktop
PRODUCTDIR=/opt/OpenCode

. $(dirname $0)/common-chromium-browser.sh

subst "s|^Name:.*|Name: opencode-desktop|" "$SPEC"

# Fix empty License field from original package
subst "s|^License:.*|License: MIT|" "$SPEC"

# Set Categories (upstream has empty or bare Development;)
fix_desktop_file "^Categories=.*" "Categories=Development;IDE;"

# Recent versions (2.6.7) ship a native binary in /usr/bin/opencode (not Electron in /opt/OpenCode).
# Rename it: /usr/bin/opencode belongs to the opencode package (CLI).
if [ -L "$BUILDROOT$PRODUCTDIR/ai.opencode" ] && [ -f "$BUILDROOT/usr/bin/opencode" ] ; then
    move_file /usr/bin/opencode /usr/bin/$PRODUCT || fatal
    ln -snf /usr/bin/$PRODUCT "$BUILDROOT$PRODUCTDIR/ai.opencode" || fatal
    fix_desktop_file /usr/bin/opencode $PRODUCT

    # these libraries are loaded via dlopen: the list from upstream rpm and libxkbcommon-x11 (needed on X11)
    add_unirequires libasound.so.2 libatk-1.0.so.0 libatk-bridge-2.0.so.0 libcairo.so.2 libcups.so.2
    add_unirequires libdbus-1.so.3 libdrm.so.2 libfontconfig.so.1 libgbm.so.1 libnspr4.so libnss3.so
    add_unirequires libpango-1.0.so.0 libxkbcommon.so.0 libxkbcommon-x11.so.0
    add_unirequires libXcomposite.so.1 libXdamage.so.1 libXfixes.so.3 libXrandr.so.2
    add_unirequires xdg-utils
    exit 0
fi

# the binary is ai.opencode since 2.4.5, ai.opencode.desktop before
OPENCODEBIN="$PRODUCTDIR/ai.opencode"
[ -f "$BUILDROOT$OPENCODEBIN" ] || OPENCODEBIN="$PRODUCTDIR/ai.opencode.desktop"

fix_desktop_file "$OPENCODEBIN" "opencode-desktop"
fix_desktop_file '"opencode-desktop"' "opencode-desktop"

add_bin_exec_command opencode-desktop "$OPENCODEBIN"

add_electron_deps

# *.musl.node are excluded from the dep scan globally in common.sh
# (__get_binary_requires), so no manual ignore is needed here.

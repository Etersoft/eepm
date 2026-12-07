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
# the binary is ai.opencode since 2.4.5, ai.opencode.desktop before
OPENCODEBIN="$PRODUCTDIR/ai.opencode"
[ -f "$BUILDROOT$OPENCODEBIN" ] || OPENCODEBIN="$PRODUCTDIR/ai.opencode.desktop"

fix_desktop_file "$OPENCODEBIN" "opencode-desktop"
fix_desktop_file '"opencode-desktop"' "opencode-desktop"

add_bin_exec_command opencode-desktop "$OPENCODEBIN"

add_electron_deps

# *.musl.node are excluded from the dep scan globally in common.sh
# (__get_binary_requires), so no manual ignore is needed here.

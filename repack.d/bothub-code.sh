#!/bin/sh

BUILDROOT="$1"
SPEC="$2"

PRODUCT=bothub-code-desktop
PRODUCTDIR=/opt/$PRODUCT

. "$(dirname "$0")/common.sh"

move_to_opt "/opt/BotHub Code" || fatal
add_bin_link_command "$PRODUCT" "$PRODUCTDIR/chat.bothub.code"
fix_desktop_file '^Exec=.*' "Exec=$PRODUCT %U"
subst 's|^Summary:.*|Summary: BotHub Code desktop client|' "$SPEC"

add_electron_deps

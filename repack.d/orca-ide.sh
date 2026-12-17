#!/bin/sh -x

BUILDROOT="$1"
SPEC="$2"
PRODUCTDIR=/opt/Orca

. "$(dirname $0)/common.sh"

# Remote server targets and Koffi's musl builds are not host dependencies.
ignore_library_path "$PRODUCTDIR/resources/orcad-template/targets"
for dir in "$BUILDROOT$PRODUCTDIR"/resources/node_modules/@koromix/koffi-linux-*/musl_* ; do
    [ -d "$dir" ] && ignore_library_path "${dir#"$BUILDROOT"}"
done

# Upstream's postinstall links the CLI launcher. The desktop entry runs Electron directly.
add_bin_link_command "$PRODUCT" "$PRODUCTDIR/resources/bin/$PRODUCT"
add_electron_deps

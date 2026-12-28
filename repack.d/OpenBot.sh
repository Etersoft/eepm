#!/bin/sh -x

BUILDROOT="$1"
SPEC="$2"
PRODUCTDIR=/opt/$3

. "$(dirname $0)/common.sh"

# Koffi's musl builds are not host dependencies.
for dir in "$BUILDROOT$PRODUCTDIR"/resources/app.asar.unpacked/node_modules/@koromix/koffi-linux-*/musl_* ; do
    if [ -d "$dir" ] ; then
        ignore_library_path "${dir#"$BUILDROOT"}"
    fi
done

#!/bin/sh -x

# It will be run with two args: buildroot spec
BUILDROOT="$1"
SPEC="$2"

. $(dirname $0)/common.sh

# Drop musl variants from the glibc package to avoid an automatic musl dependency.
for arch in x64 arm64 ; do
    remove_dir "/opt/Orca/resources/node_modules/@koromix/koffi-linux-$arch/musl_$arch"
    remove_dir "/opt/Orca/resources/orcad-template/targets/linux-$arch-musl"
done

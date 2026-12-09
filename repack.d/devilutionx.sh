#!/bin/sh -x

# It will run with two args: buildroot spec
BUILDROOT="$1"
SPEC="$2"

PRODUCT=devilutionx
PRODUCTDIR=/opt/$PRODUCT

. $(dirname $0)/common.sh

subst "s|^License: unknown$|License: Sustainable Use License|" $SPEC
subst "s|^URL:.*|URL: https://github.com/diasurgical/DevilutionX|" $SPEC
subst "s|^Summary:.*|Summary: Diablo and Hellfire for modern operating systems|" $SPEC

# binary needs bundled discord_game_sdk.so (upstream RUNPATH points to CI build dir)
move_file /usr/bin/$PRODUCT $PRODUCTDIR/$PRODUCT
move_file /usr/lib/discord_game_sdk.so $PRODUCTDIR/discord_game_sdk.so

epm assure patchelf || fatal
a='' patchelf --set-rpath '$ORIGIN' "$BUILDROOT$PRODUCTDIR/$PRODUCT" || fatal

add_bin_link_command

ignore_lib_requires discord_game_sdk.so
add_libs_requires

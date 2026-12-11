#!/bin/sh -x

BUILDROOT="$1"
SPEC="$2"

. $(dirname $0)/common.sh

add_obsoletes EpicGamesLauncher
add_provides EpicGamesLauncher

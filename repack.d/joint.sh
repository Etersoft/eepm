#!/bin/sh -x

BUILDROOT="$1"
SPEC="$2"

. $(dirname $0)/common.sh

add_obsoletes pro32connect
add_provides pro32connect
add_bin_link_command joint /opt/joint/joint

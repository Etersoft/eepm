#!/bin/sh -x
# It will run with two args: buildroot spec
BUILDROOT="$1"

SPEC="$2"

. $(dirname $0)/common.sh


[ "$(epm print info -s)" = "alt" ] || exit 0

# cnjbigufr2 (UFR II) and cnjbigsfp (UFR II LT) load libjbig via dlopen,
# so rpm autoreq does not see it, and they hang up when can't find libjbig.so libjbig.so.2.1 libjbig.so.2.0 libjbig.so.0
# source code: linux-UFRII-drv-v570-m17n/Sources/cnrdrvcups-lb-5.70-1.11.tar.xz/utar://cnrdrvcups-common-5.70/cnjbig/cnjbig.c

# old ALT has only obsoleted libjbig.so.1.6 soname: hack the binaries for it
if ! is_soname_present libjbig.so.2.1 && is_soname_present libjbig.so.1.6 ; then
    for i in $BUILDROOT/usr/bin/cnjbig* ; do
        [ -f "$i" ] || continue
        subst 's|libjbig\.so\.2\.1|libjbig.so.1.6|' "$i" $SPEC
    done
    add_unirequires libjbig.so.1.6
    exit
fi

add_unirequires libjbig.so.2.1

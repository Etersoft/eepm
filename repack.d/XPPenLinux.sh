#!/bin/sh -x
# It will run with two args: buildroot spec
BUILDROOT="$1"
SPEC="$2"
ORIGINPACKAGE="$4"

PRODUCTDIR=/opt/pentablet
PRODUCTCUR=PenTablet

. $(dirname $0)/common.sh

# deb Version is just 4.0 for all releases, take the real one from the file name
# (XPPenLinux-4.0.21_260916.deb, XPPenLinux4.0.15-260422.deb)
VERSION="$(basename "$ORIGINPACKAGE" .deb | sed -n -e 's|^XPPenLinux-\{0,1\}\([0-9][0-9.]*\)[-_][0-9]*$|\1|p')"
[ -n "$VERSION" ] && subst "s|^Version:.*|Version: $VERSION|" $SPEC

move_to_opt /usr/lib/pentablet

mkdir -p $BUILDROOT/usr/lib/pentablet/conf/xppen/

#hardcoded in binary file
for i in config.xml dialogpos.ini language.ini name_config.ini; do
    ln -s /opt/pentablet/conf/xppen/$i usr/lib/pentablet/conf/xppen/$i
    pack_file /usr/lib/pentablet/conf/xppen/$i
done


add_bin_exec_command $PRODUCTCUR $PRODUCTDIR/$PRODUCTCUR.sh

fix_desktop_file /usr/lib/pentablet/PenTablet.sh $PRODUCTCUR


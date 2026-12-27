#!/bin/sh -x

BUILDROOT="$1"
SPEC="$2"

PRODUCT=keyguard
PRODUCTDIR=/opt/$PRODUCT

. $(dirname $0)/common.sh

move_to_opt /Keyguard || fatal
move_file $PRODUCTDIR/share/applications/com.artemchep.keyguard.desktop /usr/share/applications/com.artemchep.keyguard.desktop
move_file $PRODUCTDIR/share/icons/hicolor/scalable/apps/com.artemchep.keyguard.svg /usr/share/icons/hicolor/scalable/apps/com.artemchep.keyguard.svg
move_file $PRODUCTDIR/share/metainfo/com.artemchep.keyguard.metainfo.xml /usr/share/metainfo/com.artemchep.keyguard.metainfo.xml
move_file $PRODUCTDIR/share/polkit-1/actions/com.artemchep.keyguard.policy /usr/share/polkit-1/actions/com.artemchep.keyguard.policy
remove_dir $PRODUCTDIR/share

# ALT has GnuPG 1 as gpg and GnuPG 2 as gpg2; Keyguard expects gpg 2.
if [ "$(epm print info -s)" = "alt" ] ; then
    add_requires gnupg2
    cat <<EOF2 | create_exec_file $PRODUCTDIR/bin/gpg
#!/bin/sh
exec /usr/bin/gpg2 "\$@"
EOF2
    cat <<EOF2 | create_exec_file /usr/bin/Keyguard
#!/bin/sh
export PATH="$PRODUCTDIR/bin:\$PATH"
exec "$PRODUCTDIR/bin/Keyguard" "\$@"
EOF2
else
    add_bin_link_command Keyguard $PRODUCTDIR/bin/Keyguard
fi
add_bin_link_command $PRODUCT $PRODUCTDIR/lib/app/resources/keyguard

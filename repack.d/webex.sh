#!/bin/sh -x

# It will be run with two args: buildroot spec
BUILDROOT="$1"
SPEC="$2"
PRODUCTDIR='/opt/Webex'

. $(dirname $0)/common.sh

add_bin_exec_command $PRODUCT $PRODUCTDIR/bin/CiscoCollabHost

move_file $PRODUCTDIR/bin/webex.desktop /usr/share/applications/webex.desktop
move_file $PRODUCTDIR/bin/sparklogosmall.png /usr/share/icons/hicolor/96x96/apps/webex.png

subst 's|^Exec=.*|Exec=webex %U|g' $BUILDROOT/usr/share/applications/webex.desktop
subst 's|^Icon=.*|Icon=webex.png|g' $BUILDROOT/usr/share/applications/webex.desktop

# from postinstall script
install_file .$PRODUCTDIR/bin/accessories/81-plugin-hidraw.rules /etc/udev/rules.d/81-plugin-hidraw.webex.rules
install_file .$PRODUCTDIR/bin/accessories/70-dsea.rules /etc/udev/rules.d/70-dsea.webex.rules

# Webex ships bin/libEGL.so, but QtGui needs the system libEGL.so.1.
add_unirequires libEGL.so.1

# The bundled libstdc++ is too old for Mesa and Chromaprint.
remove_file $PRODUCTDIR/lib/libstdc++.so.6

# The Qt multimedia plugin searches /opt/Webex/lib via its RUNPATH.
if [ -r /usr/lib64/ffmpeg7/libavcodec.so.61 ] && epm status --installed ffmpeg7 ; then
    add_directrequires ffmpeg7
    # libavutil dlopens this library when Webex probes hardware acceleration.
    add_unirequires libva-drm.so.2
    for lib in /usr/lib64/ffmpeg7/*.so.* ; do
        link="$PRODUCTDIR/lib/${lib##*/}"
        ln -s "$lib" "$BUILDROOT$link" || fatal
        pack_file "$link"
    done
else
    # System FFmpeg can pull in Samba, which needs system GSSAPI. Otherwise
    # keep Webex's GSSAPI: system Kerberos may conflict with its libcrypto.
    remove_file $PRODUCTDIR/lib/libgssapi_krb5.so.2
fi


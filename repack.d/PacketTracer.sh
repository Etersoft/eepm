#!/bin/sh -x
# It will run with two args: buildroot spec
BUILDROOT="$1"
SPEC="$2"

PRODUCT=packettracer
PRODUCTDIR=/opt/pt

. $(dirname $0)/common.sh

# Some releases ship read-only example directories. rpmbuild cleans them as an unprivileged user.
for dir in saves templates ; do
    [ -d "$BUILDROOT$PRODUCTDIR/$dir" ] || continue
    find "$BUILDROOT$PRODUCTDIR/$dir" -type d -exec chmod u+w {} + || fatal
done

# reenable console output
subst 's| > /dev/null 2>&1||' opt/pt/packettracer

#add_requires sudo dialog xdg-utils


if [ -d usr/share/applications ] ; then
    fix_desktop_file
else
    echo -e "[Desktop Entry]\nType=Application\nExec=/opt/pt/packettracer %f\nName=Packet Tracer\nIcon=/opt/pt/art/app.png\nTerminal=false\nStartupNotify=true\nMimeType=application/x-pkt;application/x-pka;application/x-pkz;application/x-pks;application/x-pksz;"  \
        | create_file /usr/share/applications/cisco-pt.desktop
    echo -e "[Desktop Entry]\nType=Application\nExec=/opt/pt/packettracer -uri=%u\nName=Packet Tracer\nIcon=/opt/pt/art/app.png\nTerminal=false\nStartupNotify=true\nNoDisplay=true\nMimeType=x-scheme-handler/pttp;" \
        | create_file /usr/share/applications/cisco-ptsa.desktop
fi

add_bin_link_command

for i in icudtl.dat  qtwebengine_devtools_resources.pak  qtwebengine_resources_100p.pak  qtwebengine_resources_200p.pak  qtwebengine_resources.pak ; do
    install_file opt/pt/bin/$i /opt/pt/bin/resources/$i
    remove_file /opt/pt/bin/$i
done

remove_dir /opt/pt/bin/qtwebengine_locales
ln -s /opt/pt/translations opt/pt/bin/translations
pack_file /opt/pt/bin/translations

# TODO
#Icon=/opt/pt/art/app.png

# TODO
#CONTENTS.cpio/ucpio://usr/share/icons/gnome/48x48/mimetypes
#/usr/share/icons/hicolor/48x48/mimetypes

# Fixes the problem of incorrect text display in Packet Tracer in non-GTK environments (KDE, LXDE, etc.)
cat <<EOF | create_file "$PRODUCTDIR/setenv.sh"
#!/bin/bash

if echo "\${XDG_CURRENT_DESKTOP:-}" | grep -qi 'kde'; then
    export XDG_CURRENT_DESKTOP=GNOME
fi
EOF

for f in packettracer; do
    bin_file="$BUILDROOT/$PRODUCTDIR/$f"
    [ -f "$bin_file" ] || fatal "Missing $bin_file"
    sed -i "2i . $PRODUCTDIR/setenv.sh" "$bin_file"
done

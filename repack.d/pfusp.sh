#!/bin/sh -x

# It will be run with two args: buildroot spec
BUILDROOT="$1"
SPEC="$2"

. $(dirname $0)/common.sh

for i in opt/pfusp/consumables/pfuspconsumables \
         opt/pfusp/pfuspgetinfo/pfuspgetscerror \
         opt/pfusp/pfuspgetinfo/pfuspgetscstatus ; do
   chmod 0755 "$BUILDROOT/$i" || exit 1
   mkdir -p "$BUILDROOT/usr/bin"
   name="$(basename "$i")"
   ln -sf "../../$i" "$BUILDROOT/usr/bin/$name" || exit 1
   pack_file "/usr/bin/$name"
done

PFUSCANNER="pfusp"

VERSION="$(awk '/^Version:/ {print $2; exit}' "$SPEC")"
[ -n "$VERSION" ] || fatal "Cannot determine PFUSP package version"

cat <<EOF | create_file /opt/pfusp/etc/$PFUSCANNER.conf
#SP-1120
usb 0x04c5 0x1473
#SP-1125
usb 0x04c5 0x1475
#SP-1130
usb 0x04c5 0x1476
#SP-1425
usb 0x04c5 0x1524
#SP-1120N
usb 0x04c5 0x1625
#SP-1125N
usb 0x04c5 0x1626
#SP-1130N
usb 0x04c5 0x1627
#SP-1425
usb 0x05ca 0x031b
#SP-1120N
usb 0x05ca 0x031c
#SP-1125N
usb 0x05ca 0x031d
#SP-1130N
usb 0x05ca 0x031e
#SP-2230N
usb 0x05ca 0x03e4
#SP-2240N
usb 0x05ca 0x03e5
EOF

cat <<EOF | create_file /opt/pfusp/etc/consumablessettings.xml
<Root>
<Version>${VERSION}</Version>
<Copyright>2017-2026</Copyright>
</Root>
EOF

cat <<EOF | create_file /etc/sane.d/dll.d/$PFUSCANNER
# dll.conf snippet for $PFUSCANNER
#

$PFUSCANNER
EOF

cat <<EOF | create_file /opt/pfusp/etc/simple-scan.conf
PAPER_SIZE=0
EOF

# Keep RPM sane drivers in /usr/lib64/sane.
if [ -d "$BUILDROOT/usr/lib/sane" ] ; then
    mkdir -p "$BUILDROOT/usr/lib64/sane"
    for f in "$BUILDROOT/usr/lib/sane/"* ; do
        [ -e "$f" ] || continue
        name="$(basename "$f")"
        move_file "/usr/lib/sane/$name" "/usr/lib64/sane/$name"
    done
    remove_dir /usr/lib/sane
fi

# Generate device-specific USB access rules.
while read -r kind vid pid rest; do
    [ "$kind" = "usb" ] || continue
    printf 'SUBSYSTEM=="usb", ENV{DEVTYPE}=="usb_device", ATTR{idVendor}=="%s", ATTR{idProduct}=="%s", GROUP="scanner", MODE="0664", TAG+="uaccess", ENV{libsane_matched}="yes", ENV{pfusp_driver}="yes"\n' "${vid#0x}" "${pid#0x}"
done < "$BUILDROOT/opt/pfusp/etc/pfusp.conf" |
    create_file /lib/udev/rules.d/60-pfusp.rules

# Preserve vendor diagnostic utility.
chmod 0755 "$BUILDROOT/opt/pfusp/etc/pfuspsysinfo.sh" || exit 1

add_requires "libsane"
add_libs_requires

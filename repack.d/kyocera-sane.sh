#!/bin/sh -x

# It will be run with two args: buildroot spec
BUILDROOT="$1"
SPEC="$2"

. $(dirname $0)/common.sh

# Replace the vendor rule granting write access to every USB device.
remove_file /etc/udev/rules.d/40-scanner-permissions.rules
remove_file /lib/udev/rules.d/40-scanner-permissions.rules
remove_file /usr/lib/udev/rules.d/40-scanner-permissions.rules

cat <<'EOF' | create_file /lib/udev/rules.d/60-kyocera-sane.rules
SUBSYSTEM=="usb", ENV{DEVTYPE}=="usb_device", ATTR{idVendor}=="0482", GROUP="scanner", MODE="0664", TAG+="uaccess", ENV{libsane_matched}="yes"
EOF

cat <<EOF | create_file /etc/sane.d/dll.d/kyocera
# dll.conf snippet for kyocera
#

kyocera
kyocera_gdi_a3
kyocera_wc3
kyocera_wc3_usb
EOF

# Recreate the SONAME links normally made by the vendor post-install script.
for lib in usr/lib64/libkmip.so.1.0.* usr/lib64/libkmscnapi.so usr/lib64/libkmencapi.so \
           usr/lib64/libkmadrwapi.so usr/lib64/libkmcmnapi2.so usr/lib64/sane/libsane-kyocera*.so.1.* ; do
    [ -f "$lib" ] || continue
    link="${lib%%.so*}.so.1"
    ln -s "${lib##*/}" "$link" || exit 1
    pack_file "/$link"
done

remove_dir /usr/local

add_requires libsane
add_libs_requires

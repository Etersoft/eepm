#!/bin/sh -x

BUILDROOT="$1"
SPEC="$2"

. $(dirname "$0")/common.sh

# Register the proprietary backend separately.
cat <<'CONF' | create_file /etc/sane.d/dll.d/avision
# SANE backend for Avision scanners
avision_adv
CONF

# Select the backend linked against libusb 1.0.
set -- "$BUILDROOT"/opt/apps/scanner-driver-avision/sane/libsane-avision_adv.so.*_1.0

[ "$#" -eq 1 ] && [ -f "$1" ] || \
    fatal "Cannot uniquely identify Avision libusb-1.0 backend"

backend="${1#$BUILDROOT}"

# Install package-managed symbolic links.
mkdir -p "$BUILDROOT/usr/lib64/sane"

for name in libsane-avision_adv.so libsane-avision_adv.so.1; do
    ln -s "../../..$backend" "$BUILDROOT/usr/lib64/sane/$name" || exit 1
    pack_file "/usr/lib64/sane/$name"
done

# Remove insecure vendor USB permissions.
remove_file /etc/udev/rules.d/99-avision_sane.rules
remove_file /lib/udev/rules.d/99-avision_sane.rules
remove_file /usr/lib/udev/rules.d/99-avision_sane.rules

# Restrict permissions and power settings to Avision devices.
cat <<'RULES' | create_file /lib/udev/rules.d/60-avision-sane.rules
SUBSYSTEM=="usb", ENV{DEVTYPE}=="usb_device", ATTR{idVendor}=="0638", MODE="0664", GROUP="scanner", TAG+="uaccess", ENV{libsane_matched}="yes", SYMLINK+="scanner-%k"
SUBSYSTEM=="usb", ENV{DEVTYPE}=="usb_device", ATTR{idVendor}=="0638", TEST=="power/control", ATTR{power/control}="on"
SUBSYSTEM=="usb", ENV{DEVTYPE}=="usb_device", ATTR{idVendor}=="0638", TEST!="power/control", TEST=="power/level", ATTR{power/level}="on"
RULES

add_requires "libsane"
add_libs_requires


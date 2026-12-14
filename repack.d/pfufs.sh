#!/bin/sh -x

BUILDROOT="$1"
SPEC="$2"

. $(dirname "$0")/common.sh

# Move SANE backend to the ALT x86_64 library directory.
set -- "$BUILDROOT"/usr/lib/sane/libsane-pfufs.so.1.*

[ "$#" -eq 1 ] && [ -f "$1" ] && [ ! -L "$1" ] || \
    fatal "Cannot uniquely identify PFUFS backend"

backend="$(basename "$1")"

remove_file /usr/lib/sane/libsane-pfufs.so
remove_file /usr/lib/sane/libsane-pfufs.so.1

move_file "/usr/lib/sane/$backend" "/usr/lib64/sane/$backend"

[ -f "$BUILDROOT/usr/lib64/sane/$backend" ] || \
    fatal "PFUFS backend relocation failed"

for name in libsane-pfufs.so libsane-pfufs.so.1; do
    ln -sf "$backend" "$BUILDROOT/usr/lib64/sane/$name" || exit 1
    pack_file "/usr/lib64/sane/$name"
done

# Register PFUFS without disabling the stock Fujitsu backend.
echo "pfufs" | create_file /etc/sane.d/dll.d/pfufs

# Supported scanner USB IDs from vendor package 2.8.3.
devices()
{
    cat <<'DEVICES'
04c5 151f fi-7030
04c5 14df fi-7140
04c5 14e0 fi-7240
04c5 132e fi-7160
04c5 132f fi-7260
04c5 132c fi-7180
04c5 132d fi-7280
04c5 14be fi-7460
04c5 14b8 fi-7480
04c5 1522 fi-7700S
04c5 15fc fi-800R
04c5 1601 fi-8150
04c5 1602 fi-8250
04c5 162d fi-8150U
04c5 162e fi-8250U
04c5 15ff fi-8170
04c5 1600 fi-8270
04c5 15fd fi-8190
04c5 15fe fi-8290
05ca 0307 fi-8040
05ca 03cc fi-7480
05ca 03cd fi-7460
05ca 03d0 fi-7700S
05ca 03d5 fi-800R
05ca 03d6 fi-8190
05ca 03d7 fi-8290
05ca 03d8 fi-8170
05ca 03d9 fi-8270
05ca 03da fi-8150
05ca 03db fi-8250
05ca 03dc fi-8150U
05ca 03dd fi-8250U
DEVICES
}

# Generate backend configuration.
devices | while read -r vid pid model; do
    printf '# %s\nusb 0x%s 0x%s\n\n' "$model" "$vid" "$pid"
done | create_file /opt/pfufs/etc/pfufs.conf

# Generate device-specific USB permissions.
devices | while read -r vid pid model; do
    printf '# %s\n' "$model"
    printf 'SUBSYSTEM=="usb", ENV{DEVTYPE}=="usb_device", ATTR{idVendor}=="%s", ATTR{idProduct}=="%s", GROUP="scanner", MODE="0664", TAG+="uaccess", ENV{libsane_matched}="yes", ENV{pfufs_driver}="yes"\n' "$vid" "$pid"
done | create_file /lib/udev/rules.d/60-pfufs.rules

cat <<'CONF' | create_file /opt/pfufs/etc/simple-scan.conf
PAGE_AUTO=0
PAPER_SIZE=0
CONF

VERSION="$(awk '/^Version:/ {print $2; exit}' "$SPEC")"
[ -n "$VERSION" ] || fatal "Cannot determine PFUFS package version"

cat <<XML | create_file /opt/pfufs/etc/consumablessettings.xml
<Root>
<Version>${VERSION}</Version>
<Copyright>2017-2026</Copyright>
</Root>
XML

# Preserve vendor utilities.
mkdir -p "$BUILDROOT/usr/bin"

for i in \
    opt/pfufs/consumables/pfufsconsumables \
    opt/pfufs/pfufsgetinfo/pfufsgetscerror \
    opt/pfufs/pfufsgetinfo/pfufsgetscstatus
do
    chmod 0755 "$BUILDROOT/$i" || exit 1
    name="$(basename "$i")"
    ln -sf "../../$i" "$BUILDROOT/usr/bin/$name" || exit 1
    pack_file "/usr/bin/$name"
done

chmod 0755 "$BUILDROOT/opt/pfufs/bin/pfufsscanmanager" || exit 1
chmod 0755 "$BUILDROOT/opt/pfufs/etc/pfufssysinfo.sh" || exit 1

# Keep proprietary libraries private.
# Do not replace system JPEG libraries.
# Do not enable the scan-button background service.

add_requires "libsane"
add_libs_requires

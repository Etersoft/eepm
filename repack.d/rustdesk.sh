#!/bin/sh -x

# It will be run with two args: buildroot spec
BUILDROOT="$1"
SPEC="$2"

. $(dirname $0)/common.sh

# put service file to the normal place
install_file usr/share/rustdesk/files/systemd/rustdesk.service /etc/systemd/system/$PRODUCT.service
remove_dir /usr/share/rustdesk/files/systemd

VERSION=$(grep "^Version:" $SPEC | sed -e "s|Version: ||")

if [ "$VERSION" = "1.1.8" ] || [ "$VERSION" = "1.1.9" ] ; then
echo "Note: use 1.1.x compatibility script"
echo "Categories=GNOME;GTK;Network;RemoteAccess;" >> usr/share/applications/$PRODUCT.desktop


[ "$(epm print info -s)" = "alt" ] || exit 0

add_unirequires xdotool

if ! epm install --skip-installed --no-remove python3-module-pynput ; then
    case "$(epm print info -e)" in
        ALTLinux/p9)
            # https://git.altlinux.org/tasks/316570/
            epm install --no-remove 316570
            ;;
   esac
fi

exit
fi

#### 1.2.3 and above
# New releases use /usr/lib/rustdesk for libdrmtap only. Keep that library at
# its original path and move the directory which contains the actual executable.
if [ -x usr/lib/rustdesk/rustdesk ]; then
    move_to_opt /usr/lib/rustdesk
else
    move_to_opt /usr/share/rustdesk
fi

subst "s|^Categories.*|Categories=GNOME;GTK;Network;RemoteAccess;|" usr/share/applications/$PRODUCT.desktop

add_bin_link_command

# Replace /usr with /opt in Linux is_installed().
RUSTDESK_LIB="$BUILDROOT$PRODUCTDIR/lib/librustdesk.so"
case "$(epm print info -a)" in
    x86_64)
        # x86-64: cmp dword ptr [rax], "/usr"; je <installed>.
        check_binary "$RUSTDESK_LIB" '\x81\x38/usr\x0f\x84' || fatal 'Unsupported RustDesk installation check'
        patch_binary "$RUSTDESK_LIB" '\x81\x38/usr\x0f\x84' '\x81\x38/opt\x0f\x84' || fatal
        ;;
    aarch64)
        # mov w9, #0x752f; movk w9, #0x7273, lsl #16; ldr w8, [x8]; cmp w8, w9.
        check_binary "$RUSTDESK_LIB" '\xe9\xa5\x8e\x52\x69\x4e\xae\x72\x08\x01\x40\xb9\x1f\x01\x09\x6b' || fatal 'Unsupported RustDesk installation check'
        patch_binary "$RUSTDESK_LIB" '\xe9\xa5\x8e\x52\x69\x4e\xae\x72\x08\x01\x40\xb9\x1f\x01\x09\x6b' '\xe9\xe5\x8d\x52\x09\x8e\xae\x72\x08\x01\x40\xb9\x1f\x01\x09\x6b' || fatal
        ;;
    *)
        fatal 'Unsupported RustDesk architecture'
        ;;
esac

add_unirequires curl

# KDE tray integration (issue #699): loaded at runtime, missed by autodeps.
add_unirequires libayatana-appindicator3.so.1

# Since 1.4.6 libxdo is loaded at runtime, so autodeps misses it.
# xdotool pulls in the matching libxdo version on both old and new systems.
add_unirequires xdotool

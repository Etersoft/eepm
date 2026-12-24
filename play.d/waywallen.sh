#!/bin/sh

PKGNAME=waywallen
SUPPORTEDARCHES="x86_64 aarch64"
VERSION="$2"
DESCRIPTION="Dynamic wallpaper solution for Linux desktops"
DESCRIPTION_ru="Решение для динамических обоев рабочих столов Linux"
URL="https://github.com/waywallen/waywallen"

get_remove_packages()
{
    for pkg in waywallen-kde waywallen-gnome ; do
        epm installed "$pkg" && echo "$pkg"
    done
}

get_desktop_integration()
{
    desktop_session="${XDG_CURRENT_DESKTOP:-${XDG_SESSION_DESKTOP:-}}"
    if echo "$desktop_session" | grep -Eiq 'kde|plasma' ; then
        echo waywallen-kde
    elif echo "$desktop_session" | grep -Eiq 'gnome' ; then
        echo waywallen-gnome
    fi
}

# common.sh exits early when Waywallen is current, before missing integrations can be installed.
case " $EPM_OPTIONS " in
    *' --print-url '*|*' --download-only '*|*' --save-only '*|*' --dry-run '*) ;;
    *)
        if [ "$1" = "--run" ] && epm installed waywallen ; then
            desktop_integration="$(get_desktop_integration)"
            if [ -n "$desktop_integration" ] && ! epm installed "$desktop_integration" ; then
                epm play "$desktop_integration" || exit
            fi
        fi
        ;;
esac

. $(dirname $0)/common.sh

epm assure unsquashfs squashfs-tools || fatal
arch="$(epm print info -a)"

if [ "$VERSION" = "*" ] ; then
    release_url="$(eget --get-real-url "$URL/releases/latest")"
    case "$release_url" in
        "$URL"/releases/tag/v[0-9]*) VERSION="${release_url##*/v}" ;;
        *) fatal "Can't determine latest Waywallen version" ;;
    esac
fi
PKGURL="$URL/releases/download/v$VERSION/$PKGNAME-$VERSION-$arch.AppImage"

install_pkgurl || exit

case "$EPM_OPTIONS" in
    *--download-only*|*--save-only*|*--dry-run*) exit ;;
esac

desktop_to_update=''
for pkg in waywallen-kde waywallen-gnome ; do
    if epm installed "$pkg" ; then
        desktop_to_update="$desktop_to_update $pkg"
    fi
done

if [ -z "$desktop_to_update" ] ; then
    desktop_to_update="$(get_desktop_integration)"
else
    desktop_integration="$(get_desktop_integration)"
    case " $desktop_to_update " in
        *" $desktop_integration "*) ;;
        *) [ -z "$desktop_integration" ] || desktop_to_update="$desktop_to_update $desktop_integration" ;;
    esac
fi

for pkg in $desktop_to_update ; do
    if epm installed "$pkg" ; then
        epm play --update "$pkg" || fatal "Can't update Waywallen desktop integration $pkg"
    else
        epm play "$pkg" || fatal "Can't install Waywallen desktop integration $pkg"
    fi
done

cat <<EOF

Note: run
$ serv --user waywallen on
to enable and start the Waywallen wallpaper daemon.
EOF

cat <<EOF

Optional Wallpaper Engine plugin (install once, then updated by Waywallen):
https://github.com/waywallen/open-wallpaper-engine/releases
EOF

case " $desktop_to_update " in
    *" waywallen-kde "*)
        cat <<EOF

Restart KDE Plasma:
$ systemctl --user restart plasma-plasmashell.service
EOF
        if [ "$(id -u)" != 0 ] && [ -d "${XDG_DATA_HOME:-$HOME/.local/share}/plasma/wallpapers/org.waywallen.kde" ] ; then
            cat <<EOF

Warning: a user-local Waywallen KDE extension may override the package. Remove it with:
$ kpackagetool6 --type Plasma/Wallpaper -r org.waywallen.kde
EOF
        fi
        ;;
esac

case " $desktop_to_update " in
    *" waywallen-gnome "*)
        cat <<EOF

Enable the GNOME Shell integration after login:
$ gnome-extensions enable org.waywallen.gnome@waywallen.io
EOF
        if [ "$(id -u)" != 0 ] && [ -d "${XDG_DATA_HOME:-$HOME/.local/share}/gnome-shell/extensions/org.waywallen.gnome@waywallen.io" ] ; then
            cat <<EOF

Warning: a user-local Waywallen GNOME extension may override the package. Remove it with:
$ gnome-extensions uninstall org.waywallen.gnome@waywallen.io
EOF
        fi
        ;;
esac

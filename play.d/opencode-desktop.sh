#!/bin/sh

PKGNAME=opencode-desktop
SUPPORTEDARCHES="x86_64 aarch64"
VERSION="$2"
DESCRIPTION="OpenCode desktop client"
DESCRIPTION_ru="Настольный клиент OpenCode"
URL="https://opencode.ai"

scriptdir="$(dirname "$0")"
. "$scriptdir/common.sh"

pkgtype="$(epm print info -p)"

case $pkgtype in
    rpm)
        warn_version_is_not_supported
        pkgformat="rpm"
        arch=$(epm print info -a)
        ;;
    *)
        pkgformat="deb"
        arch=$(epm print info --debian-arch)
        ;;
esac

asset="opencode-desktop-linux-$arch.$pkgformat"
if [ "$pkgtype" = deb ] && [ -z "$2" ] && [ -z "$ipfs" ] ; then
    # The catalog can lag behind upstream. Keep using the current release
    # for direct installs, as before, unless a specific version was requested.
    PKGURL="https://github.com/anomalyco/opencode/releases/latest/download/$asset"
elif [ "$pkgtype" = deb ] && [ "$VERSION" != "*" ] ; then
    PKGURL="https://github.com/anomalyco/opencode/releases/download/v$VERSION/$asset"
else
    PKGURL=$(get_github_url https://github.com/anomalyco/opencode "$asset")
fi

# Native Debian installs bypass the RPM repack script. Keep the desktop
# package and its executable distinct from the separately packaged CLI.
prepare_desktop_deb()
{
    [ -z "$print_url" ] || return 0
    case " $EPM_OPTIONS " in
        *" --download-only "*) return 0 ;;
    esac

    [ -n "$PKGURL" ] || fatal "Can't get OpenCode Desktop URL"
    cd_to_temp_dir
    eget -O "$asset" "$PKGURL" || fatal "Can't download OpenCode Desktop"
    case "$(dpkg-deb -f "$asset" Package)" in
        opencode|opencode-desktop) ;;
        *) fatal 'Unexpected OpenCode Desktop package' ;;
    esac

    dpkg-deb -R "$asset" desktop || fatal
    set -- desktop/usr/share/applications/*.desktop
    [ -f "$1" ] || fatal 'Missing OpenCode Desktop launcher'
    if [ -e desktop/usr/bin/opencode ] || [ -L desktop/usr/bin/opencode ] ; then
        mv desktop/usr/bin/opencode desktop/usr/bin/opencode-desktop || fatal
        if [ -L desktop/opt/OpenCode/ai.opencode ] ; then
            ln -snf ../../usr/bin/opencode-desktop desktop/opt/OpenCode/ai.opencode || fatal
        fi
        sed -i -E 's#^((Try)?Exec="?)(/usr/bin/)?opencode(["[:space:]]|$)#\1\3opencode-desktop\4#' "$@" || fatal
    fi

    # Include the release used by app-versions in the update comparison.
    sed -i -e 's/^Package:.*/Package: opencode-desktop/' \
        -e '/^Version: [0-9.]*$/s/$/-epm1.repacked.1/' \
        -e 's/^Maintainer:.*/Maintainer: EPM <support@eepm.ru>/' \
        -e '/^Replaces: opencode$/d' desktop/DEBIAN/control || fatal
    rm -f desktop/DEBIAN/md5sums desktop/DEBIAN/preinst desktop/DEBIAN/postinst \
        desktop/DEBIAN/prerm desktop/DEBIAN/postrm desktop/DEBIAN/triggers || fatal
    PKGURL="$PWD/opencode-desktop.deb"
    dpkg-deb --root-owner-group -Zgzip -z1 -b desktop "$PKGURL" || fatal
}

[ "$pkgtype" != deb ] || prepare_desktop_deb
export EPM_REPACK_SCRIPT=opencode-desktop
install_pkgurl

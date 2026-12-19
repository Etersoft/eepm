#!/bin/sh

PKGNAME=jellyfin-web
SUPPORTEDARCHES="x86_64 aarch64"
VERSION="$2"
DESCRIPTION="Web client for Jellyfin."
URL="https://jellyfin.org/"

. $(dirname $0)/common.sh

warn_version_is_not_supported

arch=$(epm print info -a)

baseurl=https://download1.rpmfusion.org/free/fedora

# Keep the web client on 10.11 while the server migrates the old library.
case "$(epm print version for package jellyfin-server 2>/dev/null)" in
    10.10.*)
        fatal 'Update jellyfin-server before jellyfin-web.'
        ;;
    10.11.*)
        PKGURL=$(eget --list --latest "$baseurl/updates/43/$arch/j/" "jellyfin-web-10.11.*.noarch.rpm")
        ;;
    *)
        mask="jellyfin-web-$VERSION-*.noarch.rpm"
        PKGURL=$(eget --list --latest "$baseurl/updates/45/$arch/j/" "$mask" 2>/dev/null)
        [ -n "$PKGURL" ] || PKGURL=$(eget --list --latest "$baseurl/releases/45/Everything/$arch/os/Packages/j/" "$mask")
        ;;
esac

install_pkgurl

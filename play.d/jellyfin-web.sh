#!/bin/sh

PKGNAME=jellyfin-web
SUPPORTEDARCHES="x86_64 aarch64"
VERSION="$2"
DESCRIPTION="Web client for Jellyfin."
URL="https://jellyfin.org/"

. $(dirname $0)/common.sh

warn_version_is_not_supported

arch=$(epm print info -a)

# Keep the web client on 10.11 while the server migrates the old library.
case "$(epm print version for package jellyfin-server 2>/dev/null)" in
    10.10.*)
        fatal "Update jellyfin-server before jellyfin-web."
        ;;
    10.11.*)
        PKGURL=$(eget --list --latest "https://download1.rpmfusion.org/free/fedora/updates/43/$arch/j/" "jellyfin-web-10.11.*.noarch.rpm")
        ;;
    *)
        PKGURL=$(eget --list --latest "https://download1.rpmfusion.org/free/fedora/releases/45/Everything/$arch/os/Packages/j/" "jellyfin-web*.rpm")
        ;;
esac

install_pkgurl

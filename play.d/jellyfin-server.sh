#!/bin/sh

PKGNAME=jellyfin-server
SUPPORTEDARCHES="x86_64 aarch64"
VERSION="$2"
DESCRIPTION="Jellyfin is the volunteer-built media solution that puts you in control of your media."
URL="https://jellyfin.org/"

. $(dirname $0)/common.sh

warn_version_is_not_supported

arch=$(epm print info -a)

baseurl=https://download1.rpmfusion.org/free/fedora

# Jellyfin 10.11 migrates the 10.10 library and renames library.db to library.db.old.
# Do not skip this step even on a repeated --latest before the first start.
if [ -f /var/lib/jellyfin/data/library.db ] ; then
    PKGURL=$(eget --list --latest "$baseurl/updates/43/$arch/j/" "jellyfin-server-10.11.*.$arch.rpm")
    install_pkgurl || exit
    info 'Start Jellyfin 10.11 with matching jellyfin-web and wait for the database migration to finish. Then update jellyfin-server and jellyfin-web again.'
    exit 0
fi

mask="jellyfin-server-$VERSION-*.$arch.rpm"
PKGURL=$(eget --list --latest "$baseurl/updates/45/$arch/j/" "$mask" 2>/dev/null)
[ -n "$PKGURL" ] || PKGURL=$(eget --list --latest "$baseurl/releases/45/Everything/$arch/os/Packages/j/" "$mask")

install_pkgurl || exit

echo "Note: You also need to install jellyfin-web using the command:
# epm play jellyfin-web
or change the parameter in /etc/sysconfig/jellyfin:
JELLYFIN_WEB_OPT=\"--webdir=/opt/jellyfin-web\" to JELLYFIN_WEB_OPT=\"--nowebclient\""

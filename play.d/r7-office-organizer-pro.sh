#!/bin/sh

PKGNAME=r7-organizer-pro
SUPPORTEDARCHES="x86_64"
VERSION="$2"
DESCRIPTION="R7 Office Organizer Pro for Linux from the official site"
DESCRIPTION_ru="R7 Office Организатор Pro для Linux с официального сайта"
URL="https://support.r7-office.ru/download/organizer-pro/"

. $(dirname $0)/common.sh

case $(epm print info -p) in
    rpm)
        mask="centos/r7-organizer-pro-${VERSION}-redos.x86_64.rpm"
        old_mask="centos/r7-organizer-pro-${VERSION}-redos7.x86_64.rpm"
        ;;
    *)
        mask="debian/r7-organizer-pro_${VERSION}-debian_amd64.deb"
        old_mask="debian/r7-organizer-pro_${VERSION}-debian12_amd64.deb"
        ;;
esac

case $(epm print info -e) in
    AstraLinuxSE/*)
        # https://download.r7-office.ru/organizer/astra/r7-organizer-pro_3.6.4.0-astralinux_amd64.deb
        mask="astra/r7-organizer-pro_${VERSION}-astralinux_amd64.deb"
        old_mask=""
        ;;
    ALTLinux/*)
        # https://download.r7-office.ru/organizer/alt/r7-organizer-pro-3.6.4.0-altlinux.x86_64.rpm
        mask="alt/r7-organizer-pro-${VERSION}-altlinux.x86_64.rpm"
        old_mask=""
        ;;
esac

if [ "$VERSION" = "*" ] ; then
    PKGURL=$(eget -U --list --latest "$URL" "$mask")
else
    PKGURL="https://download.r7-office.ru/organizer/$mask"
    if [ -n "$old_mask" ] && ! eget --check-url "$PKGURL" ; then
        PKGURL="https://download.r7-office.ru/organizer/$old_mask"
    fi
fi

install_pkgurl

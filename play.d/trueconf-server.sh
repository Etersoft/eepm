#!/bin/sh

PKGNAME=trueconf-server
SKIPREPACK=1
SUPPORTEDARCHES="x86_64"
VERSION="$2"
DESCRIPTION="TrueConf server for Linux from the official site"
DESCRIPTION_ru="Сервер TrueConf для Linux с официального сайта"
URL="https://trueconf.ru"

. $(dirname $0)/common.sh

distr="$(epm print info -e)"
case "$distr" in
    ALTLinux/p11|ALTLinux/Sisyphus) ;;
    *) warn_version_is_not_supported ;;
esac

distrversion=$(epm print info -v)
case "$distr" in
    ALTLinux/p11|ALTLinux/Sisyphus)
        repo="https://mirror.trueconf.ru/altlinux/p11/x86_64/RPMS.non-free"
        if [ "$VERSION" = "*" ] ; then
            PKGURL="$(eget --list --latest "$repo/" 'trueconf-server-*-altp11.x86_64.rpm')"
        else
            PKGURL="$repo/trueconf-server-$VERSION-altp11.x86_64.rpm"
        fi
        ;;
    ALTLinux/p10)
        PKGURL="https://mirror.trueconf.ru/altlinux/p10/x86_64/RPMS.non-free/trueconf-server-${VERSION}*.x86_64.rpm"
        ;;
    ALTLinux/c10f*)
        PKGURL="https://mirror.trueconf.ru/altlinux/c10f1/x86_64/RPMS.non-free/trueconf-server-${VERSION}*.x86_64.rpm"
        ;;
    ALTLinux/p9)
        PKGURL="https://mirror.trueconf.ru/altlinux/p9/x86_64/RPMS.non-free/trueconf-${VERSION}*.x86_64.rpm"
        ;;
    AstraLinuxSE/1.7*)
        PKGURL="https://mirror.trueconf.ru/astra17/pool/non-free/t/trueconf-server/trueconf_server_${VERSION}*_amd64.deb"
        ;;
    AstraLinuxSE/1.8*)
        PKGURL="https://mirror.trueconf.ru/astra17/pool/non-free/t/trueconf-server/trueconf_server_${VERSION}*_amd64.deb"
        ;;
    Debian/*)
        URL="https://mirror.trueconf.ru/debian/pool/non-free/t/trueconf-server/trueconf-server_${VERSION}-*deb${distrversion}_amd64.deb"
        ;;
    Ubuntu/*)
        URL="https://mirror.trueconf.ru/ubuntu/pool/non-free/t/trueconf-server/trueconf-server_${VERSION}-*ubt${distrversion}_amd64.deb"
        ;;
    RedOS/*)
        [ "$distrversion" = "7.3" ] && distrversion="7.3.5"
        PKGURL="https://mirror.trueconf.ru/redos/$distrversion/x86_64/release/trueconf-server-${VERSION}*.x86_64.rpm"
        ;;
    *)
        fatal "$(epm print info -e) is not supported"
esac

[ -n "$PKGURL" ] || fatal "Can't get the TrueConf Server package URL"
if [ -n "$print_url" ] ; then
    printf '%s\n' "$PKGURL"
    exit
fi

# %pre asks for the server admins via dialog and fails without a terminal,
# so use its noninteractive mode (only root will be in tcadmins).
# Set TCADMINS_USERS=user1,user2 to skip the question.
if [ -z "$TCADMINS_USERS" ] && { [ -n "$auto" ] || ! [ -t 0 ] ; } ; then
    export DEBIAN_FRONTEND=noninteractive
fi

case "$distr: $EPM_OPTIONS " in
    ALTLinux/Sisyphus:*' --download-only '*) ;;
    ALTLinux/Sisyphus:*)
        # The vendor builds for p11. Fetch missing versioned Boost packages
        # from p11 together with the server, without adding a repository.
        cd_to_temp_dir
        [ -n "$PKGDIR" ] || fatal "Can't create a temporary directory for TrueConf Server"
        eget -O trueconf-server.rpm "$PKGURL" || fatal "Can't download TrueConf Server"
        requirements="$(a='' rpm -qp --requires trueconf-server.rpm)" || fatal "Can't read TrueConf Server requirements"
        packages=""
        for package in $(printf '%s\n' "$requirements" | awk '$1 ~ /^libboost_[a-z0-9_]+[0-9]+\.[0-9]+\.[0-9]+$/ {print $1}' | sort -u); do
            epm installed "$package" >/dev/null 2>&1 || packages="$packages $package"
        done
        set --
        if [ -n "$packages" ] ; then
            boost_repo="https://mirror.yandex.ru/altlinux/p11/branch/x86_64/RPMS.classic/"
            boost_rpms="$(eget --list "$boost_repo" 'libboost_*.x86_64.rpm')" ||
                fatal "Can't list ALT p11 Boost packages"
            for package in $packages; do
                url="$(printf '%s\n' "$boost_rpms" | awk -F/ -v prefix="$package-" 'index($NF, prefix) == 1' | sort -V | tail -n 1)"
                [ -n "$url" ] || fatal "Can't find $package in ALT p11"
                set -- "$@" "$url"
            done
        fi
        epm install --scripts "$PWD/trueconf-server.rpm" "$@"
        exit
        ;;
esac

# the server is not configured without package scripts (users, database, services)
epm install --scripts "$PKGURL" || exit

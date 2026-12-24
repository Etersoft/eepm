#!/bin/sh

PKGNAME=okular-csp
distr_info="$(dirname "$0")/../bin/distr_info"
[ -x "$distr_info" ] || distr_info=distr_info
case "$("$distr_info" -e)" in
    ALTLinux/p11|ALTLinux/Sisyphus) PKGNAME=okular-gost ;;
esac
# TODO: okular-gost contains ugly hack with libcurl
SKIPREPACK=1
SUPPORTEDARCHES="x86_64"
VERSION="$2"
DESCRIPTION="Okular GOST (free version) with CryptoPro support from the official site"
DESCRIPTION_ru="Okular GOST (бесплатная версия) с поддержкой КриптоПро с официального сайта"
URL="https://packages.lab50.net"
REPOURL="https://packages.lab50.net"

# TODO: remove repo too
case "$1" in
    "--remove")
        epm remove $(epm qp okular-csp-) $(epm qp poppler-csp-) okular-gost
        epm repo remove okular
        exit
        ;;
esac

. $(dirname $0)/common.sh

warn_version_is_not_supported

# see
# https://okulargost.ru/info.html
# http://packages.lab50.net/okular/install

distr=$(epm print info -e)
distrib=$(epm print info --repo-name)
vendor=$(epm print info -s)

# Strict supported list
case $(epm print info -e) in
    Debian/1*|Ubuntu/2*)
        ;;
    AstraLinuxSE/1.7*)
        distrib=alse17
        additional_packages="libkf5js5=5.78.0-0ubuntu2+alse17 libkf5jsapi5=5.78.0-0ubuntu2+alse17"
        ;;
    AstraLinuxSE/1.8*)
        distrib=alse18
        ;;
    Fedora/*|ROSA/2021.1|ROSA/13|RedOS/7.3|RedOS/8.0)
        distrib=$vendor
        ;;
    ALTLinux/p10|ALTLinux/p11|ALTLinux/Sisyphus)
        [ "$distrib" = "Sisyphus" ] && distrib="p11"
        ;;
    *)
        fatal "Unsupported distro $(epm print info -e). Ask application vendor for a support."
        ;;
esac


# CryptoPro needed for install
if [ "$PKGNAME" = okular-csp ] && ! epm qp "cprocsp-" >/dev/null ; then
    # TODO: install ecryptomgr here and check ecryptomgr status cryptopro
    fatal "Install CryptoPro before (install ecryptomgr package and check https://github.com/Etersoft/ecryptomgr )"
# TODO: check:
# $ tar -xf linux-amd64_deb.tgz -C /tmp
# $ sudo /tmp/linux-amd64_deb/install.sh cprocsp-rdr-gui-gtk
fi


pkgsystem=$(epm print info -g)

case $vendor in
    alt)
        package="$PKGNAME"
        if [ "$PKGNAME" = okular-gost ] ; then
            # The vendor separates the viewer from its CryptoPro integration.
            if epm installed lsb-cprocsp-capilite-64 cprocsp-pki-cades-64 cprocsp-rdr-gui-gtk-64 >/dev/null 2>&1 ; then
                package=okular-csp
            else
                info 'Installing Okular GOST. PDF signing requires CryptoPro CSP and CAdES.'
            fi
        else
            epm installed lsb-cprocsp-capilite-64 || fatal "lsb-cprocsp-capilite-64 is not installed. Use 'ecryptomgr install cryptopro' to install it."
            epm installed cprocsp-pki-cades-64 || fatal "cprocsp-pki-cades-64 is not installed. Use 'ecryptomgr install cades' to install it."
        fi
        epm repo addkey "$REPOURL/lab50.gpg"
        epm repo add --disabled --name lab50 "rpm [lab50] $REPOURL/okular/alt $distrib/x86_64 okulargost"
        epm install "lab50/$package" $additional_packages
        exit
        ;;
esac

case $pkgsystem in
    apt-dpkg)
        epm repo addkey "$REPOURL/lab50.gpg"
        epm repo add --disabled --name lab50 "deb $REPOURL/okular $distrib main non-free"
        epm install lab50/$PKGNAME $additional_packages
        ;;
    dnf-rpm)
        epm repo add "$REPOURL/okular/$distrib/okularcsp.repo"
        epm update
        epm install $PKGNAME $additional_packages
        ;;
esac

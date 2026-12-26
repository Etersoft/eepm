#!/bin/sh

PKGNAME=duplicati
SUPPORTEDARCHES="x86_64 aarch64"
VERSION="$2"
DESCRIPTION="Duplicati from the official site"
DESCRIPTION_ru="Duplicati с официального сайта"
URL="https://www.duplicati.com/"

. $(dirname $0)/common.sh

is_openssl_enough 3 || is_openssl_enough 1.1 || fatal "There is no needed OpenSSL 3 or 1.1 in the system."

warn_version_is_not_supported

case "$(epm print info -a)" in
    x86_64) arch=x64 ;;
    aarch64) arch=arm64 ;;
    *) fatal "Unsupported Duplicati architecture" ;;
esac

# The old beta installer feed is frozen at the Mono-based 2.0.8.1 release.
PKGURL="$(get_github_url https://github.com/duplicati/duplicati "duplicati-*_stable_*-linux-$arch-gui.deb")" || exit 1

install_pkgurl

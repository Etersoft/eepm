#!/bin/sh

PKGNAME=cursor-agent
SUPPORTEDARCHES="x86_64 aarch64"
VERSION="$2"
DESCRIPTION="Cursor Agent CLI - AI coding agent from Cursor"
DESCRIPTION_ru="Cursor Agent CLI - ИИ-агент для программирования от Cursor"
URL="https://www.cursor.com/cli"

. $(dirname $0)/common.sh

arch="$(epm print info -a)"
case "$arch" in
    x86_64)
        arch=x64
        ;;
    aarch64)
        arch=arm64
        ;;
esac

if [ "$VERSION" = "*" ] ; then
    install_script="$(fetch_url https://cursor.com/install)" || fatal "Can't fetch Cursor installer"
    VERSION="$(printf '%s\n' "$install_script" | sed -n 's|.*downloads.cursor.com/lab/\([^/][^/]*\)/.*|\1|p' | head -n1)"
    [ -n "$VERSION" ] || fatal "Can't get latest version from Cursor installer"
else
    # RPM versions keep the date but replace dashes in the build suffix.
    case "$VERSION" in
        ????.??.??[.~]*)
            build="${VERSION#????.??.??}"
            VERSION="${VERSION%"$build"}$(printf '%s' "$build" | tr '.~' '-')"
            ;;
    esac
fi

PKGURL="https://downloads.cursor.com/lab/$VERSION/linux/$arch/agent-cli-package.tar.gz"
install_pack_pkgurl

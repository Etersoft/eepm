#!/bin/sh

# Resolve the name at runtime, including for the installed applications table.
# The vendor's native Desktop DEB also calls itself opencode.
set_cli_package()
{
    PKGNAME=opencode
    [ "$PKGFORMAT" = deb ] || return 0
    dpkg-query -L "$PKGNAME" 2>/dev/null |
        grep -Eq '^/usr/share/applications/(ai\.opencode(\.desktop)?|opencode-desktop)\.desktop$' || return 0
    case "$1" in
        --installed|--installed-version|--package-name) exit 1 ;;
        --update) exit 0 ;;
        --run)
            case " $EPM_OPTIONS " in
                *" --print-url "*|*" --download-only "*) return 0 ;;
            esac
            ;;
        --remove) ;;
        *) return 0 ;;
    esac
    echo 'The installed opencode package is OpenCode Desktop. Refusing to replace or remove it as the CLI.' >&2
    exit 1
}
set_cli_package "$1"

SUPPORTEDARCHES="x86_64 aarch64"
VERSION="$2"
DESCRIPTION="The AI coding agent built for the terminal."
DESCRIPTION_ru="ИИ-агент для программирования, созданный для терминала"
URL="https://github.com/anomalyco/opencode"

scriptdir="$(dirname "$0")"
. "$scriptdir/common.sh"

arch="$(epm print info -a)"

case "$arch" in
    x86_64)
        arch="x64"
        ;;
    aarch64)
        arch="arm64"
        ;;
esac

PKGURL=$(get_github_url "$URL" "opencode-linux-$arch.tar.gz")

install_pack_pkgurl

#!/bin/sh

PKGNAME=Sunshine
SUPPORTEDARCHES="x86_64 aarch64"
VERSION="$2"
RELEASE="$3"
DESCRIPTION="Self-hosted game stream host for Moonlight"
DESCRIPTION_ru="Самостоятельно размещаемый хост игрового стриминга для Moonlight"
TIPS="Run epm play Sunshine=<version> to install specific version (e.g. 2026.516.143833)."
URL="https://github.com/SunshineStream/Sunshine"

. $(dirname $0)/common.sh

is_openssl_enough 3 || fatal "There is no needed OpenSSL 3 in the system."

arch=$(epm print info -a)

# ALT p11 ships miniupnpc 17, as used by the Ubuntu 22.04 build.
case "$(epm print info -e)" in
    ALTLinux/p11)
        case "$arch" in
            x86_64) debarch=amd64 ;;
            aarch64) debarch=arm64 ;;
        esac
        export EPM_REPACK_SCRIPT=Sunshine
        if [ -n "$CHECKED_VERSION" ] ; then
            VERSION="*"
        fi
        ;;
esac

if [ "$VERSION" = "*" ] ; then
    release_url="$(eget --get-real-url "$URL/releases/latest")"
    case "$release_url" in
        "$URL"/releases/tag/v[0-9]*) VERSION="${release_url##*/v}" ;;
        *) VERSION="$(get_github_tag "$URL")" ;;
    esac
    [ -n "$VERSION" ] || fatal "Can't get the stable Sunshine release"
    RELEASE=1
fi

release="${RELEASE%%[.+]*}"
[ "$release" = "*" ] && release=1
if [ -n "$debarch" ] ; then
    PKGURL="$URL/releases/download/v$VERSION/sunshine_${VERSION}-${release}+ubuntu22.04_$debarch.deb"
else
    PKGURL="$URL/releases/download/v$VERSION/Sunshine-$VERSION-$release.fc43.$arch.rpm"
fi

install_pkgurl

cat <<'EOF'

Note: run
# setcap cap_sys_admin+p /usr/bin/sunshine
to enable permissions for KMS capture (Capture of most Wayland-based desktop environments will fail unless this step is performed.)
EOF

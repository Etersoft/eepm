#!/bin/sh

PKGNAME="$(basename $0 .sh)"
SUPPORTEDARCHES="x86_64"
DESCRIPTION=''
URL="https://browser-resources.s3.yandex.net/linux/codecs_snap.json"

. $(dirname $0)/common.sh

CODECS_JSON="https://browser-resources.s3.yandex.net/linux/codecs_snap.json"
JSON="$(eget -O- "$CODECS_JSON")"

BROWSER_PKG="${PKGNAME%-codecs-ffmpeg-extra}"

case "$PKGNAME" in
    *beta*)
        BROWSER_BIN=/opt/yandex/browser-beta/yandex_browser
        ;;
    *)
        BROWSER_BIN=/opt/yandex/browser/yandex_browser
        ;;
esac

[ -x "$BROWSER_BIN" ] || fatal "$BROWSER_PKG is not installed. Install it first with: epm play $BROWSER_PKG"

# The Chromium version (156.0.8078.2530) ends with the same build number as the package version (26.12.1.2530).
# Do not search for Chrome/<version>: since 26.12 the binary does not contain it as a single string.
BROWSER_VERSION="$(epm print version for package "$BROWSER_PKG" 2>/dev/null | head -n1)"
[ -n "$BROWSER_VERSION" ] || fatal "Can't get version of the installed package $BROWSER_PKG"

VERSION=$(grep -aow "[1-9][0-9][0-9]\.0\.[0-9]*\.${BROWSER_VERSION##*.}" "$BROWSER_BIN" | head -n1 | cut -d. -f1)
[ -n "$VERSION" ] || fatal "Can't detect browser Chrome version from $BROWSER_BIN"


FFMPEG_PATH="$(echo "$JSON" | parse_json_value "[\"$VERSION\",\"path\"]")"
PKGURL="$(echo "$JSON" | parse_json_value "[\"$VERSION\",\"url\"]")"

install_pack_pkgurl "$VERSION" "" "$FFMPEG_PATH"

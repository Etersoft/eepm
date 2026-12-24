#!/bin/sh

BASEPKGNAME=yandex-browser
SUPPORTEDARCHES="x86_64"
PRODUCTALT="stable beta"
VERSION="$2"
DESCRIPTION="Yandex browser from the official site"
DESCRIPTION_ru="Яндекс Браузер с официального сайта"
URL="https://browser.yandex.ru/"
TIPS="Run 'epm play yandex-browser=beta' to install beta version of the browser."

. $(dirname $0)/common.sh

warn_version_is_not_supported

# See also https://aur.archlinux.org/cgit/aur.git/tree/PKGBUILD?h=yandex-browser-beta

URL="https://repo.yandex.ru/yandex-browser"

FULLVERSION="$(build_full_version "$VERSION" "$RELEASE")"
[ -n "$FULLVERSION" ] || FULLVERSION="$VERSION*"

if [ "$(epm print info -p)" = "rpm" ] ; then
    # https://repo.yandex.ru/yandex-browser/rpm/stable/x86_64/yandex-browser-stable-23.1.1.1114-1.x86_64.rpm
    PKGURL="$URL/rpm/$BRANCH/x86_64/$(epm print constructname $PKGNAME "$FULLVERSION" x86_64 rpm)"
else
    # https://repo.yandex.ru/yandex-browser/deb/pool/main/y/yandex-browser-beta/yandex-browser-beta_23.5.4.682-1_amd64.deb
    PKGURL="$URL/deb/pool/main/y/$PKGNAME/$(epm print constructname $PKGNAME "$FULLVERSION" amd64 deb)"
fi

if [ "$(epm print info -s)" = "redos" ] ; then
    BRANCH="stable"
    PKGURL="$URL/rpm/redos/x86_64/$(epm print constructname $PKGNAME "$FULLVERSION" x86_64 rpm)"
fi

install_pkgurl

epm play $PKGNAME-codecs-ffmpeg-extra

# Yandex Browser plays some media (e.g. RuTube below 480p) via GStreamer, not only
# the bundled ffmpeg; the distro package depends on the GStreamer codecs, so pull
# them in here too. https://bugzilla.altlinux.org/57450
# (do not fail the install if some codec is unavailable).
epm prescription gstreamer || warning "Failed to install GStreamer codecs (some media may not play)"

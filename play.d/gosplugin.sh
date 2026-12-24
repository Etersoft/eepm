#!/bin/sh

PKGNAME=gosuslugi-plugin
SUPPORTEDARCHES="x86_64"
VERSION="$2"
DESCRIPTION="Official plugin for signing in to Gosuslugi using an electronic signature certificate and signing documents with an enhanced qualified electronic signature (UKEP)"
DESCRIPTION_ru="Официальный плагин для входа на Госуслуги по сертификату электронной подписи и подписания документов усиленной квалифицированной электронной подписью (УКЭП)"
URL="https://www.gosuslugi.ru/landing/gosplugin"

. $(dirname $0)/common.sh

warn_version_is_not_supported

case "$(epm print info -p)" in
    rpm)
        PKGURL="https://gu-st.ru/content/Gosplugin/Gosplugin_Alt-RedOS_Installer.rpm.zip"
        ;;
    *)
        PKGURL="https://gu-st.ru/content/Gosplugin/Gosplugin_Linux-Debian_Installer.deb.zip"
        ;;
esac

# some gu-st.ru CDN nodes (NGENIX) keep a stale file forever under the plain URL,
# query string makes the node fetch the actual file from origin
if [ "$VERSION" = "*" ] ; then
    PKGURL="$PKGURL?v=$(date +%Y%m%d)"
else
    PKGURL="$PKGURL?v=$VERSION"
fi

install_pack_pkgurl || fatal

echo
echo "Не забудьте также установить расширение для браузера:"
echo "  • Chrome / Chromium / Edge / Яндекс —  https://chromewebstore.google.com/detail/%D0%B3%D0%BE%D1%81%D0%BF%D0%BB%D0%B0%D0%B3%D0%B8%D0%BD/jabjbhgjaidecageckilhonbggakppme/"
echo "  • Firefox — https://addons.mozilla.org/ru/firefox/addon/%D0%B3%D0%BE%D1%81%D0%BF%D0%BB%D0%B0%D0%B3%D0%B8%D0%BD/"


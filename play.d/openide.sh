#!/bin/sh

BASEPKGNAME=openIDE
PRODUCTALT="'' eap"
SUPPORTEDARCHES="x86_64 aarch64"
VERSION="$2"
DESCRIPTION="openIDE - Free IDE based on IntelliJ IDEA Community Edition"
DESCRIPTION_ru="openIDE - бесплатная IDE на основе IntelliJ IDEA Community Edition"
URL="https://openide.ru/"
TIPS="Run 'epm play openide=eap' to install EAP version."

. $(dirname $0)/common.sh

arch=$(epm print info -a)
case "$arch" in
    x86_64)
        arch=""
        ;;
    arm64 | aarch64)
        arch="-aarch64"
        ;;
esac

if [ "$BRANCH" = "eap" ] ; then
    eap="-eap"
    download_payload="https://openide.ru/download-eap/_payload.json"
    eap_pkgurl_field=linux_tar_gz
    [ "$arch" = "-aarch64" ] && eap_pkgurl_field=linux_aarch64_tar_gz
    # tarball always extracts as openIDE-VERSION/, so repack creates openIDE package
    override_pkgname "$BASEPKGNAME"
else
    eap=""
    download_page="https://openide.ru/download/"
fi

if [ "$VERSION" = "*" ]; then
    if [ "$BRANCH" = "eap" ] ; then
        # Nuxt payload stores field values as indexes in the root array.
        pkgurl_index="$(get_json_value "$download_payload" '[5,"'$eap_pkgurl_field'"]')"
        if [ -n "$pkgurl_index" ] ; then
            PKGURL="$(get_json_value "$download_payload" "[$pkgurl_index]")"
            case "$PKGURL" in
                https://*.tar.gz) install_pack_pkgurl; exit ;;
            esac
        fi
        VERSION=""
    else
        VERSION="$(eget -q -O- "$download_page" | grep "Сборка:" | sed -e "s|.*Сборка:</span>[[:space:]]||" -e "s|</p>.*||")"
    fi

    if [ -z "$VERSION" ] ; then
        VERSION="$(eget -q -O- 'https://download.openide.ru/?marker=0' |
            sed 's|</Key>|</Key>\n|g' |
            sed -nE "s|.*<Key>[0-9.]+/openIDE-([0-9.]+)${eap}${arch}\.tar\.gz</Key>.*|\1|p" |
            sort -V | tail -n1)"
        [ -n "$VERSION" ] || fatal "Can't get an openIDE$eap Linux build for this architecture"
    fi
fi

# https://download.openide.ru/252.27397.103.1/openIDE-252.27397.103.1.tar.gz
# https://download.openide.ru/253.28294.334.1/openIDE-253.28294.334.1-eap.tar.gz
# https://download.openide.ru/253.28294.334.1/openIDE-253.28294.334.1-eap-aarch64.tar.gz
PKGURL="https://download.openide.ru/$VERSION/openIDE-$VERSION${eap}${arch}.tar.gz"

install_pack_pkgurl

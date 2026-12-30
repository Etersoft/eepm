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

# Nuxt stores links as indexes. Resolve both objects in the same payload,
# since their positions can change between builds.
get_eap_url()
{
    fetch_url "$download_payload" | epm --inscript --quiet tool json -b |
        awk -F '\t' -v field="$eap_pkgurl_field" '
            index($1, ",\"" field "\"]") && $2 ~ /^[0-9]+$/ { ref="[" $2 "]" }
            $1 ~ /^\[[0-9]+\]$/ { urls[$1]=$2 }
            END { print urls[ref] }
        ' | tr -d '"'
}

if [ "$VERSION" = "*" ]; then
    if [ "$BRANCH" = "eap" ] ; then
        PKGURL="$(get_eap_url)"
        case "$PKGURL" in
            https://*.tar.gz) install_pack_pkgurl; exit ;;
        esac
        VERSION=""
    else
        VERSION="$(eget -q -O- "$download_page" | grep "Сборка:" | sed -e "s|.*Сборка:</span>[[:space:]]||" -e "s|</p>.*||")"
    fi

    if [ -z "$VERSION" ] ; then
        for index_url in 'https://download.openide.ru/?marker=0' 'https://download.openide.ru/' ; do
            VERSION="$(eget -q -O- "$index_url" |
                sed 's|</Key>|</Key>\n|g' |
                sed -nE "s|.*<Key>[0-9.]+/openIDE-([0-9.]+)${eap}${arch}\.tar\.gz</Key>.*|\1|p" |
                sort -V | tail -n1)"
            [ -z "$VERSION" ] || break
        done
        [ -n "$VERSION" ] || fatal "Can't get an openIDE$eap Linux build for this architecture"
    fi
fi

# https://download.openide.ru/252.27397.103.1/openIDE-252.27397.103.1.tar.gz
# https://download.openide.ru/253.28294.334.1/openIDE-253.28294.334.1-eap.tar.gz
# https://download.openide.ru/253.28294.334.1/openIDE-253.28294.334.1-eap-aarch64.tar.gz
PKGURL="https://download.openide.ru/$VERSION/openIDE-$VERSION${eap}${arch}.tar.gz"

install_pack_pkgurl

#!/bin/sh

PKGNAME=webex
SUPPORTEDARCHES="x86_64"
VERSION="$2"
DESCRIPTION='AI-driven collaboration and customer experience that works for you'
DESCRIPTION_ru="Совместная работа и обслуживание клиентов на основе ИИ, которые работают для вас"
URL="https://www.webex.com/"

. $(dirname $0)/common.sh

warn_version_is_not_supported

pkgtype="$(epm print info -p)"

case "$pkgtype" in
    rpm)
        install_ffmpeg7_if_needed "$1"
        PKGURL="https://binaries.webex.com/WebexDesktop-CentOS-Official-Package/Webex.rpm"
        ;;
    deb)
        PKGURL="https://binaries.webex.com/WebexDesktop-Ubuntu-Official-Package/Webex.deb"
        ;;
    *)
        PKGURL="https://binaries.webex.com/WebexDesktop-Ubuntu-Official-Package/Webex.deb"
        ;;
esac

install_pkgurl


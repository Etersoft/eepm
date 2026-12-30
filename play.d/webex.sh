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
        # Webex's Qt multimedia plugin still needs FFmpeg 7.
        if [ -z "$print_url" ] ; then
            for lib in libavformat.so.61 libavcodec.so.61 libavutil.so.59 libswresample.so.5 libswscale.so.8 ; do
                [ -r "/usr/lib64/ffmpeg7/$lib" ] && continue
                is_soname_present "$lib" && continue
                epm status --installable "$lib()(64bit)" 2>/dev/null && continue
                epm play ffmpeg7 || fatal
                break
            done
        fi
        PKGURL="https://binaries.webex.com/WebexDesktop-CentOS-Official-Package/Webex.rpm"
        ;;
    deb)
        PKGURL="https://binaries.webex.com/WebexDesktop-Ubuntu-Official-Package/Webex.deb"
        ;;
    *)
        PKGURL="https://binaries.webex.com/WebexDesktop-Ubuntu-Official-Package/Webex.deb"
        ;;
esac

install_libavformat61_on_sisyphus
install_pkgurl


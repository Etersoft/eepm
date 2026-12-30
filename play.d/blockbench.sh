#!/bin/sh

PKGNAME=Blockbench
VERSION="$2"
SUPPORTEDARCHES="x86_64"
DESCRIPTION='A low-poly 3D model editor'
DESCRIPTION_ru="Редактор низкополигональных 3D-моделей"
URL="https://blockbench.net"

. $(dirname $0)/common.sh


pkgtype=$(epm print info -p)
case "$(epm print info -e):$pkgtype" in
    ALTLinux/*:rpm)
        # Older ALT releases cannot extract the stripped CPIO payload in the upstream RPM.
        ext="deb"
        ;;
    *:rpm)
        ext="rpm"
        ;;
    *)
        ext="deb"
        ;;
esac

if [ "$VERSION" != "*" ] ; then
    PKGURL="https://github.com/JannisX11/blockbench/releases/download/v$VERSION/Blockbench_$VERSION.$ext"
else
    PKGURL=$(get_github_url "https://github.com/JannisX11/blockbench" "Blockbench_*.$ext")
fi

install_pkgurl

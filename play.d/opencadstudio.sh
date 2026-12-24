#!/bin/sh

PKGNAME=OpenCADStudio
SUPPORTEDARCHES="x86_64 aarch64"
VERSION="$2"
DESCRIPTION="Open CAD Studio: 2D/3D CAD with DWG/DXF support and GPU rendering"
DESCRIPTION_ru="Open CAD Studio: 2D/3D САПР с поддержкой DWG/DXF и рендерингом на GPU"
URL="https://www.opencadstudio.com/"

. $(dirname $0)/common.sh

arch="$(epm print info -a)"

if [ "$VERSION" = "*" ] ; then
    PKGURL="$(get_github_url https://github.com/HakanSeven12/OpenCADStudio "OpenCADStudio-v*-linux-$arch.AppImage")"
else
    PKGURL="https://github.com/HakanSeven12/OpenCADStudio/releases/download/v$VERSION/OpenCADStudio-v$VERSION-linux-$arch.AppImage"
fi

install_pkgurl

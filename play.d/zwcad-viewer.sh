#!/bin/sh

PKGNAME=zwcad-viewer
SUPPORTEDARCHES="x86_64"
DESCRIPTION="ZWCAD Viewer from the official site"
DESCRIPTION_ru="ZWCAD Viewer с официального сайта"
URL="https://sapr-soft.ru/zwcad_viewer"

. $(dirname $0)/common.sh

warn_version_is_not_supported

VERSION="2.1.5"
#PKGURL="https://sapr-soft.ru/download/Viewer/ZWCAD_Viewer_Beta.tar.gz"
PKGURL="https://sapr-soft.ru/download/Viewer/ZWCAD_Viewer_for_Linux_Beta.zip"

install_pack_pkgurl $VERSION

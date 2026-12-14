#!/bin/sh

PKGNAME=pfusp
SUPPORTEDARCHES="x86_64"
VERSION="$2"
DESCRIPTION="Ricoh SP Series Image Scanner Driver for Linux"
URL="https://www.pfu.ricoh.com/global/scanners/fi/dl/agree/ubuntu-64-231-sp.html"

. $(dirname $0)/common.sh

warn_version_is_not_supported

VERSION=2.3.1

# check URL to upgrade the version
PKGURL="https://origin.pfultd.com/downloads/IMAGE/driver/ubuntu/231/pfusp-ubuntu_2.3.1_amd64.deb"

# repack always, even for deb system (broken preinst script)
install_pkgurl --repack

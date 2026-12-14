#!/bin/sh

PKGNAME=pfufs
SUPPORTEDARCHES="x86_64"
VERSION="$2"
DESCRIPTION="Ricoh fi Series Image Scanner Driver for Linux"
URL="https://www.pfu.ricoh.com/global/scanners/fi/dl/agree/ubuntu-64-283-fi.html"

. $(dirname $0)/common.sh

warn_version_is_not_supported

VERSION=2.8.3

PKGURL="https://origin.pfultd.com/downloads/IMAGE/fi/ubuntu/283/pfufs-ubuntu_2.8.3_amd64.deb"

# Repack to avoid vendor maintainer scripts and integrate with SANE.
install_pkgurl --repack

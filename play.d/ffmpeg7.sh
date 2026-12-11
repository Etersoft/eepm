#!/bin/sh

PKGNAME=ffmpeg7
SUPPORTEDARCHES="x86_64"
VERSION="$2"
DESCRIPTION="FFmpeg 7 runtime libraries for applications such as Webex"
URL="https://github.com/FFmpeg-Builds/FFmpeg-Builds"

. $(dirname $0)/common.sh

warn_version_is_not_supported

# The latest builds no longer include the 7.1 branch.
PKGURL="$URL/releases/download/autobuild-2026-07-31-14-10/ffmpeg-n7.1.5-12-g1fdbca85aa-linux64-lgpl-shared-7.1.tar.xz"

install_pack_pkgurl

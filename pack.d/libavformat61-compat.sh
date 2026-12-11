#!/bin/sh

TAR="$1"
RETURNTARNAME="$2"

. $(dirname $0)/common.sh

version="$(a='' rpm -qp --qf '%{VERSION}' "$TAR")" || fatal "Can't read the FFmpeg RPM version"
release="$(a='' rpm -qp --qf '%{RELEASE}' "$TAR")" || fatal "Can't read the FFmpeg RPM release"
license="$(a='' rpm -qp --qf '%{LICENSE}' "$TAR")" || fatal "Can't read the FFmpeg RPM license"

rpm2cpio "$TAR" | cpio -idmu --quiet './usr/lib64/libavformat.so.61*' || fatal "Can't extract libavformat61"
[ -s usr/lib64/libavformat.so.61 ] || fatal "Missing libavformat.so.61 in $TAR"

pkg="$PRODUCT-$version-$release.tar"
erc pack "$pkg" usr || fatal
cat <<EOF >"$pkg.eepm.yaml"
name: $PRODUCT
version: $version
release: $release
group: System/Libraries
license: $license
url: https://ffmpeg.org/
summary: FFmpeg 7 libavformat compatibility library for ALT Sisyphus
description: FFmpeg 7 libavformat library from ALT p11 with dependencies resolved on Sisyphus.
provides: libavformat.so.61()(64bit)
conflicts: libavformat61
EOF

return_tar "$pkg"

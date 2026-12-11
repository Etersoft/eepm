#!/bin/sh

TAR="$1"
RETURNTARNAME="$2"

. $(dirname $0)/common.sh

VERSION=7.1.5
sha256=f5f0ad52c6ee28a222eb10838c231469a10ad325f84063d3bc0aadf08164b3ec
echo "$sha256  $TAR" | sha256sum -c - || fatal "Unexpected FFmpeg archive"
tar -xf "$TAR" --strip-components=1 --wildcards '*/lib/*.so.*' '*/LICENSE.txt' || fatal

# Do not register these globally: unlike ALT's libavcodec61 this build lacks VDPAU.
mkdir -p usr/lib64/ffmpeg7 usr/share/doc/ffmpeg7 || fatal
for lib in libavformat.so.61 libavcodec.so.61 libavutil.so.59 libswresample.so.5 libswscale.so.8 ; do
    install -m755 "lib/$lib" "usr/lib64/ffmpeg7/$lib" || fatal
done
mv LICENSE.txt usr/share/doc/ffmpeg7/ || fatal

PKGNAME=$PRODUCT-$VERSION.tar
erc pack "$PKGNAME" usr || fatal

cat <<EOF >"$PKGNAME.eepm.yaml"
name: $PRODUCT
version: $VERSION
group: System/Libraries
license: LGPLv3
url: https://github.com/FFmpeg-Builds/FFmpeg-Builds
summary: FFmpeg 7 runtime libraries
description: Private FFmpeg 7 runtime libraries in /usr/lib64/ffmpeg7 for applications built against the 7.1 ABI.
EOF

return_tar "$PKGNAME"

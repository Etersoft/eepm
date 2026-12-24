#!/bin/sh -x

BUILDROOT="$1"
SPEC="$2"

. $(dirname $0)/common.sh

# Work around WebKitGTK rendering issues on Wayland with NVIDIA.
fix_desktop_file "^Exec=prism" "Exec=env WEBKIT_DMABUF_RENDERER_FORCE_SHM=1 WEBKIT_SKIA_ENABLE_CPU_RENDERING=1 prism" || exit 1

# The tray loads this library at runtime, so RPM's ELF dependency scanner misses it.
add_unirequires "libayatana-appindicator3.so.1()(64bit)"
add_unirequires /usr/bin/ffmpeg

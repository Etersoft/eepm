#!/bin/sh -x
# It will run with two args: buildroot spec
BUILDROOT="$1"
SPEC="$2"

. $(dirname $0)/common.sh

# optional media plugins of the bundled JRE (JavaFX) for all FFmpeg versions
ignore_lib_requires 'libavcodec.*' 'libavformat.*'

# SWT loads GTK 3 with dlopen, so the soname scanner does not see it
add_unirequires libgtk-3.so.0

# the bundled JRE loads fontconfig with dlopen (AWT/Java2D, used by SWT SVG icons)
add_unirequires libfontconfig.so.1

# SWT Browser (Information Center, hovers) loads WebKitGTK with dlopen
add_unirequires libwebkit2gtk-4.1.so.0

# STM32CubeProgrammer needs the system libusb, but the copy bundled with OpenOCD hides it from the soname scanner
add_unirequires libusb-1.0.so.0

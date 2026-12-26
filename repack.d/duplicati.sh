#!/bin/sh -x

BUILDROOT="$1"
SPEC="$2"

. $(dirname $0)/common.sh

# LTTng is only used for optional .NET tracing
ignore_lib_requires liblttng-ust.so.0

# loaded at runtime by Avalonia
add_unirequires libICE.so.6 libSM.so.6

# loaded at runtime by .NET (ICU and OpenSSL)
add_unirequires libicu openssl

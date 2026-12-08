#!/bin/sh -x

# It will be run with two args: buildroot spec
BUILDROOT="$1"
SPEC="$2"

. $(dirname $0)/common.sh

# avdmanager, apkanalyzer, lint and others are Java applications
add_requires java-openjdk

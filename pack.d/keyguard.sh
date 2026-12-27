#!/bin/sh

TAR="$1"
RETURNTARNAME="$2"
VERSION="$3"
URL="$4"

. $(dirname $0)/common.sh

[ -n "$VERSION" ] || VERSION="$(basename "$TAR" | sed -e 's/^Keyguard-//' -e 's/-linux-.*//')"
[ -n "$VERSION" ] || fatal "Can't get package version"

cat <<EOF2 >"$TAR.eepm.yaml"
name: $PRODUCT
version: $VERSION
group: Other
license: Proprietary
url: https://keyguard.dev/
summary: Password manager for Bitwarden and KeePass
description: Third-party client for Bitwarden and KeePass (KDBX) with offline access, password autofill, passkeys, SSH authentication, Git commit signing and security auditing for compromised or reused passwords.
upstream_file: $(basename "$TAR")
EOF2

return_tar "$TAR"

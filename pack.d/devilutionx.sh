#!/bin/sh

TAR="$1"
RETURNTARNAME="$2"

. $(dirname $0)/common.sh

# upstream tarball contains ready devilutionx.rpm built by CPack
erc --here unpack "$TAR" || fatal
[ -s devilutionx.rpm ] || fatal "Can't find devilutionx.rpm in $TAR"

return_tar devilutionx.rpm

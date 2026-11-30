#!/bin/sh

TAR="$1"
RETURNTARNAME="$2"
VERSION="$3"

. $(dirname $0)/common.sh

[ -n "$VERSION" ] || fatal "Can't get AWS CLI version"

PKGNAME=$PRODUCT-$VERSION

# Keep the bundled runtime next to the executables, as in the AWS installer.
erc --here unpack "$TAR" || fatal
[ -f aws/dist/aws ] && [ -f aws/dist/aws_completer ] || fatal "Invalid AWS CLI archive"
mkdir -p usr/bin opt || fatal
mv aws/dist opt/aws-cli || fatal
chmod 755 opt/aws-cli/aws opt/aws-cli/aws_completer || fatal
ln -s /opt/aws-cli/aws usr/bin/aws || fatal
ln -s /opt/aws-cli/aws_completer usr/bin/aws_completer || fatal

erc pack "$PKGNAME.tar" usr opt || fatal

cat <<EOF >"$PKGNAME.tar.eepm.yaml"
name: $PRODUCT
group: Development/Tools
license: Apache-2.0
url: https://aws.amazon.com/cli/
summary: AWS Command Line Interface v2
description: Command line tool for managing Amazon Web Services.
EOF

return_tar "$PKGNAME.tar"

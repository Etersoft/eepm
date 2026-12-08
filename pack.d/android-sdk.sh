#!/bin/sh

TAR="$1"
RETURNTARNAME="$2"
VERSION="$3"
URL="$4"

. $(dirname $0)/common.sh

TOOLSDIR=opt/$PRODUCT/cmdline-tools/latest

mkdir -p $(dirname $TOOLSDIR)
erc --here unpack "$TAR" || fatal
[ -d cmdline-tools ] || fatal "There is no cmdline-tools dir in $TAR"
mv cmdline-tools $TOOLSDIR || fatal

if [ -z "$VERSION" ] ; then
    VERSION="$(grep '^Pkg.Revision=' $TOOLSDIR/source.properties | sed -e 's|^Pkg.Revision=||')"
    [ -n "$VERSION" ] || fatal "Can't get version for $PRODUCT"
fi

PKGNAME=$PRODUCT-$VERSION

# The tools find SDK root by their own location (<sdk>/cmdline-tools/latest),
# so use wrappers to work with SDK in user home directory, like Android Studio does.
mkdir -p usr/bin
cat <<EOF >usr/bin/sdkmanager
#!/bin/sh
SDK="\${ANDROID_HOME:-\${ANDROID_SDK_ROOT:-\$HOME/Android/Sdk}}"
for i in "\$@" ; do
    case "\$i" in
        --sdk_root|--sdk_root=*)
            exec /$TOOLSDIR/bin/sdkmanager "\$@"
            ;;
    esac
done
mkdir -p "\$SDK"
exec /$TOOLSDIR/bin/sdkmanager --sdk_root="\$SDK" "\$@"
EOF

cat <<EOF >usr/bin/avdmanager
#!/bin/sh
SDK="\${ANDROID_HOME:-\${ANDROID_SDK_ROOT:-\$HOME/Android/Sdk}}"
# avdmanager gets SDK root from toolsdir property only (the last definition wins)
AVDMANAGER_OPTS="\$AVDMANAGER_OPTS -Dcom.android.sdkmanager.toolsdir=\$SDK/cmdline-tools/latest" exec /$TOOLSDIR/bin/avdmanager "\$@"
EOF
chmod 755 usr/bin/sdkmanager usr/bin/avdmanager

erc pack $PKGNAME.tar opt usr || fatal

cat <<EOF >$PKGNAME.tar.eepm.yaml
name: $PRODUCT
group: Development/Other
license: Proprietary
url: https://developer.android.com/tools
summary: Android SDK Command-line Tools
description: Android SDK Command-line Tools (sdkmanager, avdmanager, apkanalyzer, lint and others). SDK components are installed to ~/Android/Sdk or \$ANDROID_HOME.
upstream_file: $(basename "$TAR")
EOF

return_tar $PKGNAME.tar

#!/bin/sh

PKGNAME=android-sdk
SUPPORTEDARCHES="x86_64"
VERSION="$2"
DESCRIPTION='Android SDK Command-line Tools (sdkmanager, avdmanager) for SDK in ~/Android/Sdk'
DESCRIPTION_ru="Android SDK Command-line Tools (sdkmanager, avdmanager) для SDK в каталоге ~/Android/Sdk"
URL="https://developer.android.com/tools"

. $(dirname $0)/common.sh

REPOURL="https://dl.google.com/android/repository"

# print "version zipname" pairs for Linux cmdline-tools from the SDK repository index
list_cmdline_tools()
{
    fetch_url "$REPOURL/repository2-3.xml" | awk '
        /<remotePackage path="cmdline-tools;/ { p=$0; sub(/.*path="cmdline-tools;/, "", p); sub(/".*/, "", p) }
        p && /<url>commandlinetools-linux-/ { u=$0; gsub(/.*<url>|<\/url>.*/, "", u); print p, u; p="" }'
}

LIST="$(list_cmdline_tools)"
[ -n "$LIST" ] || fatal "Can't get cmdline-tools list from $REPOURL"

if [ "$VERSION" = "*" ] ; then
    ZIP="$(echo "$LIST" | awk '$1 == "latest" { print $2; exit }')"
    VERSION="$(echo "$LIST" | awk -v z="$ZIP" '$1 != "latest" && $2 == z { print $1; exit }')"
else
    ZIP="$(echo "$LIST" | awk -v v="$VERSION" '$1 == v { print $2; exit }')"
fi
[ -n "$ZIP" ] && [ -n "$VERSION" ] || fatal "Can't find cmdline-tools $VERSION in $REPOURL"

PKGURL="$REPOURL/$ZIP"

install_pack_pkgurl "$VERSION" || exit

echo
echo 'Use sdkmanager and avdmanager to install SDK components to ~/Android/Sdk (or $ANDROID_HOME), for example:'
echo '  sdkmanager "platform-tools" "emulator" "platforms;android-35" "system-images;android-35;google_apis;x86_64"'
echo '  avdmanager create avd -n test -k "system-images;android-35;google_apis;x86_64"'
echo '  ~/Android/Sdk/emulator/emulator -avd test'

#!/bin/sh

PKGNAME=millennium
SUPPORTEDARCHES="x86_64"
VERSION="$2"
DESCRIPTION="Open-source modding framework for Steam Client themes and plugins"
DESCRIPTION_ru="Открытый фреймворк модификации тем и плагинов Steam Client"
URL="https://github.com/SteamClientHomebrew/Millennium"

. $(dirname $0)/common.sh

if [ "$VERSION" = "*" ] ; then
    VERSION=$(get_github_tag "$URL")
fi

# https://github.com/SteamClientHomebrew/Millennium/releases/download/v3.6.1/millennium-v3.6.1-linux-x86_64.tar.gz
PKGURL="$URL/releases/download/v$VERSION/millennium-v$VERSION-linux-x86_64.tar.gz"

install_pack_pkgurl "$VERSION" || exit

cat <<EOF

Run as a regular user to enable Millennium for Steam:
$ millennium-setup
Restart Steam to load Millennium.

Before removing the package, run as a regular user:
$ millennium-setup --remove
Steam installed via Flatpak or Snap is not supported.
EOF

#!/bin/sh

PKGNAME=keyguard
SUPPORTEDARCHES="x86_64 aarch64"
VERSION="$2"
DESCRIPTION="Bitwarden and KeePass client with autofill, passkeys, SSH authentication and Git commit signing"
DESCRIPTION_ru="Клиент Bitwarden и KeePass с автозаполнением, ключами доступа, SSH-аутентификацией и подписью коммитов Git"
URL="https://github.com/AChep/keyguard-app"

. $(dirname $0)/common.sh

arch="$(epm print info -a)"
# Release tags contain a date rather than the package version.
PKGURL="$(get_github_url "$URL" "Keyguard-$VERSION-linux-$arch.tar.gz")"

install_pack_pkgurl

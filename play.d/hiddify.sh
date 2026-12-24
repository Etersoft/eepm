#!/bin/sh
PKGNAME=hiddify
SUPPORTEDARCHES="x86_64"
VERSION="$2"
DESCRIPTION="Multi-platform auto-proxy client supporting Sing-box, X-ray, TUIC, Hysteria, Reality, Trojan, SSH and more. Free, open-source, secure and ad-free"
DESCRIPTION_ru="Кроссплатформенный клиент автоматического прокси с поддержкой Sing-box, X-ray, TUIC, Hysteria, Reality, Trojan, SSH и других. Бесплатный, открытый, безопасный и без рекламы"
URL="https://github.com/hiddify/hiddify-app"

. $(dirname $0)/common.sh

if ! is_glibc_enough 2.34 ; then
	fatal "Версия glibc слишком старая, обновите свою систему"
fi

PKGURL="$(get_github_url "$URL" "Hiddify-Debian-x64.deb")"

install_pkgurl

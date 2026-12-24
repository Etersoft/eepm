#!/bin/sh

PKGNAME=karing
VERSION="$2"
SUPPORTEDARCHES="x86_64"
DESCRIPTION="Simple & Powerful proxy utility - singbox GUI based on flutter"
DESCRIPTION_ru="Простая и мощная прокси-утилита - GUI для sing-box на Flutter"
URL="https://karing.app/"

. $(dirname $0)/common.sh

case "$(epm print info -p)" in
rpm)
	pkgtype=rpm
	;;
*)
	pkgtype=deb
	;;
esac

if [ "$VERSION" = "*" ]; then
	PKGURL=$(get_github_url "https://github.com/KaringX/karing/" "karing_*_linux_amd64.$pkgtype")
else
	# GitHub uses dots as version separator (1.2.14.1701), app-versions may use plus (1.2.14+1701)
	VERSION="$(echo "$VERSION" | tr '+' '.')"
	PKGURL="https://github.com/KaringX/karing/releases/download/v${VERSION}/karing_${VERSION}_linux_amd64.$pkgtype"
fi

install_pkgurl

cat <<EOF

Note: For TUN mode functionality, sudo must be enabled in the system:
$ su -
# control sudowheel enabled
# exit

This allows Karing to create TUN interfaces for system-wide traffic routing.
EOF

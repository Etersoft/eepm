#!/bin/sh

PKGNAME=podman-desktop
SUPPORTEDARCHES="x86_64 aarch64"
VERSION="$2"
DESCRIPTION="is the best free and open source tool to work with Containers and Kubernetes for developers."
DESCRIPTION_ru="Podman Desktop - лучший бесплатный инструмент с открытым исходным кодом для работы с контейнерами и Kubernetes"
URL="https://podman-desktop.io/"

. $(dirname $0)/common.sh

repo=https://github.com/podman-desktop/podman-desktop
case "$(epm print info --debian-arch)" in
    arm64) suffix=-arm64 ;;
    amd64)
        # Upstream added the x64 suffix in 1.25.0.
        suffix=-x64
        if [ "$VERSION" != "*" ] && is_version_older "$VERSION" 1.25.0 ; then
            suffix=
        fi
        ;;
esac
file="$PKGNAME-$VERSION$suffix.tar.gz"
if [ "$VERSION" = "*" ] ; then
    PKGURL=$(get_github_url "$repo" "$file")
else
    PKGURL="$repo/releases/download/v$VERSION/$file"
fi
install_pkgurl

#!/usr/bin/env bash
set -euo pipefail

family=$1
role=$2
case "$family" in
  alt)
    sed -i 's|http://ftp.altlinux.org/pub/distributions/ALTLinux|http://download.etersoft.ru/pub/ALTLinux|g' /etc/apt/sources.list.d/alt.list
    apt-get update
    case "$role" in
      build) exec apt-get -y install rpm-build rpm-build-intro gettext-tools make git-core ;;
      summary) extra=(git python3) ;;
      download) extra=(kubo patool squashfs-tools fontconfig dpkg unzip 7-zip tar gzip xz bzip2 zstd) ;;
      test) extra=(squashfs-tools fontconfig) ;;
    esac
    apt-get -y install "$PWD/ci-packages/alt/eepm.rpm" wget glibc-pthread "${extra[@]}"
    ;;
  debian)
    export DEBIAN_FRONTEND=noninteractive
    apt-get update
    if [ "$role" = build ]; then
      exec apt-get -y install --no-install-recommends build-essential debhelper git
    fi
    apt-get -y install ./ci-packages/debian/eepm.deb wget ca-certificates xz-utils zstd
    ;;
  fedora)
    if [ "$role" = build ]; then
      exec dnf -y install rpm-build make gettext tar gzip findutils git-core
    fi
    dnf -y install ./ci-packages/fedora/eepm.rpm wget ca-certificates
    ;;
  *) echo "Unsupported package family: $family" >&2; exit 1 ;;
esac

/usr/bin/epm --version
test "$(/usr/bin/epm --short --version)" = "$(awk '/^Version:/ {print $2; exit}' eepm.spec)"
test -d /etc/eepm/play.d

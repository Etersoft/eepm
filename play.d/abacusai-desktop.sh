#!/bin/sh

PKGNAME=da-desktop
SUPPORTEDARCHES="x86_64 aarch64"
VERSION="$2"
DESCRIPTION="AbacusAI Desktop AI assistant"
DESCRIPTION_ru="Настольный ИИ-ассистент AbacusAI"
URL="https://desktop.abacus.ai/"

. $(dirname $0)/common.sh

arch="$(epm print info -a)"
if [ "$VERSION" = "*" ] ; then
    case "$arch" in
        x86_64) platform=linux-x64 ;;
        aarch64) platform=linux-arm64 ;;
        *) fatal "Unsupported architecture $arch" ;;
    esac
    # result.version is a commit ID. The download directory uses result.name.
    VERSION="$(get_json_value "https://abacus.ai/api/_getCodeLlmVersion?platform=$platform&quality=stable" '["result","name"]')"
    [ -n "$VERSION" ] && [ "$VERSION" != null ] || fatal "Can't get AbacusAI Desktop version"
fi

case "$(epm print info -p)" in
    rpm)
        filename="abacusai-app-$VERSION-el8.$arch.rpm"
        ;;
    *)
        filename="abacusai-app_${VERSION}_$(epm print info --debian-arch).deb"
        ;;
esac

PKGURL="https://downloads.abacus.ai/abacusai/releases/$VERSION/$filename"
install_pkgurl

#!/bin/sh

PKGNAME=qwen-code
SUPPORTEDARCHES="x86_64 aarch64" # any
VERSION="$2"
DESCRIPTION="Open-source AI agent based on Gemini CLI by QwenLM"
DESCRIPTION_ru="Открытый ИИ-агент от QwenLM на основе Gemini CLI"
URL="https://github.com/QwenLM/qwen-code"

. $(dirname $0)/common.sh

if [ "$VERSION" = "*" ] ; then
    # GitHub releases also include SDK tags unrelated to the CLI.
    VERSION="$(get_json_value 'https://registry.npmjs.org/@qwen-code/qwen-code/latest' '["version"]')"
    [ -n "$VERSION" ] && [ "$VERSION" != null ] || fatal "Can't get Qwen Code CLI version from npm"
fi

PKGURL="https://registry.npmjs.org/@qwen-code/qwen-code/-/qwen-code-${VERSION}.tgz"

install_pack_pkgurl

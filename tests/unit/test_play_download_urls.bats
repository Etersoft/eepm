#!/usr/bin/env bats

setup() {
    cd "$BATS_TEST_TMPDIR"
    ln -s "$BATS_TEST_DIRNAME/../../play.d" play
    # Keep common.sh from finding the checkout's epm ahead of the test stub.
    mkdir recipes
    ln -s "$PWD"/play/{common,common-outformat,cursor-agent,realvnc-viewer,trainchinese,qwen-code,freeoffice,abacusai-desktop,cisco-secure-client,jdownloader2,vintasoft-web-twain-service,librewolf}.sh recipes/
    export PATH="$PWD:$PATH" SYSTEMARCH=x86_64 EPM_OPTIONS=--print-url EPMVERSION=3.64.77
    export EGET_IPFS_DB="$PWD/db"
    cat > epm <<'STUB'
#!/bin/sh
case "$*" in
    "tool eget -q -O- "*/app-versions/*) echo "$CATALOG 1" ;;
    "print info -a") echo "$SYSTEMARCH" ;;
    "print info -p") echo "$PKGFORMAT" ;;
    "status --installed glibc-core") exit 0 ;;
    "status --installed glibc-core 2.35") exit "${OLD_GLIBC:-0}" ;;
    'tool eget --list --latest https://codeberg.org/librewolf/bsys6/releases '*)
        echo "$6" > wolf-mask
        echo 'https://dl.librewolf.net/librewolf/162.0.1-2/librewolf-162.0.1-2-linux-x86_64-rpm.rpm' ;;
    "print info --debian-arch")
        case "$SYSTEMARCH" in x86_64) echo amd64 ;; aarch64) echo arm64 ;; esac ;;
    'tool json --get-json-value https://abacus.ai/api/_getCodeLlmVersion?platform=linux-'*'&quality=stable ["result","name"]')
        echo "$4" > abacus-api
        echo "$DESKTOP_VERSION" ;;
    'tool eget --list --latest https://www.freeoffice.com/en/support/installation/linux softmaker-freeoffice-*-amd64.tgz')
        echo 'https://www.softmaker.net/down/softmaker-freeoffice-2026-1509-amd64.tgz' ;;
    'tool json --get-json-value https://registry.npmjs.org/@qwen-code/qwen-code/latest ["version"]')
        touch npm-requested
        echo "$NPM_VERSION" ;;
    "tool eget -O- https://yrityksille.elisa.fi/"*)
        touch elisa-requested
        for v in 5.1.9.9 5.1.23.1 5.1.24.1; do
            echo "https://static.elisa.com/files/cisco-secure-client-linux64-$v-predeploy-deb-k9.tgz"
        done ;;
    "tool eget -H Range:bytes=0-8191 -O- https://jdownloader.org/jdownloader2")
        touch jd-requested
        echo "$JD_HEAD" ;;
    "pack "*) touch pack-requested; echo "$*" ;;
    "tool eget --list --latest https://www.vintasoft.com/"*" VintasoftWebTwainService-*.rpm")
        touch vinta-requested
        echo "$VINTA_URL"
        exit "${VINTA_STATUS:-0}" ;;
    "install "*) touch install-requested; echo "$*" ;;
    "--quiet tool eget -q -O- https://cursor.com/install")
        touch installer-requested
        echo 'DOWNLOAD_URL="https://downloads.cursor.com/lab/2026.12.29-c9d2c23/${OS}/${ARCH}/agent-cli-package.tar.gz"' ;;
    *) exit 1 ;;
esac
STUB
    chmod +x epm
}

@test "LibreWolf builds exact catalog and explicit URLs without reading Codeberg" {
    export CATALOG=162.0.1 PKGFORMAT=rpm
    run sh recipes/librewolf.sh --run
    [ "$status" -eq 0 ]
    [ "${lines[-1]}" = "https://dl.librewolf.net/librewolf/162.0.1-1/librewolf-162.0.1-1-linux-x86_64-rpm.rpm" ]
    run env SYSTEMARCH=aarch64 PKGFORMAT=deb sh recipes/librewolf.sh --run 158.0.1 2
    [ "${lines[-1]}" = "https://dl.librewolf.net/librewolf/158.0.1-2/librewolf-158.0.1-2-linux-arm64-deb.deb" ]
    run env OLD_GLIBC=1 sh recipes/librewolf.sh --run 162.0.1-2
    [[ "${lines[-1]}" == */162.0.1-2/librewolf-162.0.1-2-linux-x86_64-deb.deb ]]
    [ ! -e wolf-mask ]
}

@test "LibreWolf looks up the release for a version without a build number" {
    export PKGFORMAT=rpm
    run sh recipes/librewolf.sh --run 162.0.1
    [ "$status" -eq 0 ]
    [ "$(cat wolf-mask)" = 'librewolf-162.0.1-*-linux-x86_64-rpm.rpm' ]
    run env EPM_OPTIONS="--latest --print-url" sh recipes/librewolf.sh --run
    [ "$status" -eq 0 ]
    [ "$(cat wolf-mask)" = 'librewolf-*-linux-x86_64-rpm.rpm' ]
}

@test "cursor-agent restores build separators from catalog versions without fetching the installer" {
    for version in 2026.12.23.045d656 2026.12.23~045d656 2026.12.23-045d656; do
        run env CATALOG="$version" sh recipes/cursor-agent.sh --run
        [ "$status" -eq 0 ]
        [ "${lines[-1]}" = "https://downloads.cursor.com/lab/2026.12.23-045d656/linux/x64/agent-cli-package.tar.gz" ]
    done
    [ ! -e installer-requested ]
}

@test "cursor-agent supports timestamped versions and latest on arm64" {
    export SYSTEMARCH=aarch64
    run sh recipes/cursor-agent.sh --run 2026.01.02.03.04.05.abc123
    [ "${lines[-1]}" = "https://downloads.cursor.com/lab/2026.01.02-03-04-05-abc123/linux/arm64/agent-cli-package.tar.gz" ]
    run env EPM_OPTIONS="--latest --print-url" sh recipes/cursor-agent.sh --run
    [ "${lines[-1]}" = "https://downloads.cursor.com/lab/2026.12.29-c9d2c23/linux/arm64/agent-cli-package.tar.gz" ]
    [ -e installer-requested ]
}

@test "realvnc-viewer uses the Latest alias for catalog releases with and without IPFS" {
    export CATALOG=8.7.0.16
    for db in "$PWD/db" ""; do
        for type in rpm deb; do
            run env EGET_IPFS_DB="$db" PKGFORMAT="$type" sh recipes/realvnc-viewer.sh --run
            [ "$status" -eq 0 ]
            [[ "${lines[-1]}" == */RealVNC-Connect-Viewer-Latest-Linux-x64."$type" ]]
        done
    done
}

@test "realvnc-viewer keeps explicitly requested versions for IPFS" {
    run env PKGFORMAT=rpm sh recipes/realvnc-viewer.sh --run 8.6.2.18
    [ "$status" -eq 0 ]
    [[ "${lines[-1]}" == */RealVNC-Connect-Viewer-8.6.2.18-Linux-x64.rpm ]]
}

@test "trainchinese prints the archived deb without initializing IPFS" {
    run env CATALOG=1.0 EGET_IPFS_DB="" sh recipes/trainchinese.sh --run
    [ "$status" -eq 0 ]
    [[ "${lines[-1]}" == ipfs://Qm*"?filename=trainchineseDesktop.deb" ]]
}

@test "trainchinese never sends the vendor HTML to epm install" {
    export EPM_OPTIONS="" CATALOG=1.0
    run env EGET_IPFS_DB="" sh recipes/trainchinese.sh --run
    [ "$status" -ne 0 ]
    [[ "$output" == *"--ipfs"* ]]
    [ ! -e install-requested ]
    run sh recipes/trainchinese.sh --run 2.0
    [ "$status" -ne 0 ]
    [ ! -e install-requested ]
    run sh recipes/trainchinese.sh --run
    [ "$status" -eq 0 ]
    [[ "${lines[-1]}" == "install "*ipfs://Qm*"?filename=trainchineseDesktop.deb" ]]
}

@test "qwen-code uses the npm CLI version even when the latest GitHub release is an SDK" {
    export EPM_OPTIONS="--latest --print-url"
    run env NPM_VERSION=0.35.0 sh recipes/qwen-code.sh --run
    [ "$status" -eq 0 ]
    [ -e npm-requested ]
    [ "${lines[-1]}" = "https://registry.npmjs.org/@qwen-code/qwen-code/-/qwen-code-0.35.0.tgz" ]
    run env NPM_VERSION=null sh recipes/qwen-code.sh --run
    [ "$status" -ne 0 ]
}

@test "qwen-code uses explicit and catalog versions without a registry lookup" {
    run sh recipes/qwen-code.sh --run 0.30.3
    [[ "${lines[-1]}" == */qwen-code-0.30.3.tgz ]]
    run env CATALOG=0.31.1 sh recipes/qwen-code.sh --run
    [[ "${lines[-1]}" == */qwen-code-0.31.1.tgz ]]
    [ ! -e npm-requested ]
}

@test "freeoffice follows the vendor page and preserves versioned links for older builds" {
    run env EPM_OPTIONS="--latest --print-url" sh recipes/freeoffice.sh --run
    [ "$status" -eq 0 ]
    [[ "${lines[-1]}" == */softmaker-freeoffice-2026-1509-amd64.tgz ]]
    run env CATALOG=1509 sh recipes/freeoffice.sh --run
    [[ "${lines[-1]}" == */softmaker-freeoffice-2026-1509-amd64.tgz ]]
    run sh recipes/freeoffice.sh --run 1238
    [[ "${lines[-1]}" == */softmaker-freeoffice-2024-1238-amd64.tgz ]]
}

@test "abacusai-desktop selects stable vendor releases for each Linux architecture and format" {
    export EPM_OPTIONS="--latest --print-url" DESKTOP_VERSION=2.5.10
    for pair in x86_64:x64:amd64 aarch64:arm64:arm64; do
        IFS=: read -r SYSTEMARCH platform debarch <<< "$pair"
        export SYSTEMARCH
        run env PKGFORMAT=rpm sh recipes/abacusai-desktop.sh --run
        [ "$status" -eq 0 ]
        [[ "$(cat abacus-api)" == *"platform=linux-$platform&quality=stable" ]]
        [ "${lines[-1]}" = "https://downloads.abacus.ai/abacusai/releases/2.5.10/abacusai-app-2.5.10-el8.$SYSTEMARCH.rpm" ]
        run env PKGFORMAT=deb sh recipes/abacusai-desktop.sh --run
        [ "$status" -eq 0 ]
        [[ "${lines[-1]}" == */2.5.10/abacusai-app_2.5.10_"$debarch".deb ]]
    done
}

@test "abacusai-desktop fetches a pinned version directly and rejects missing release metadata" {
    run env PKGFORMAT=rpm sh recipes/abacusai-desktop.sh --run 2.3.4
    [ "$status" -eq 0 ]
    [[ "${lines[-1]}" == https://downloads.abacus.ai/*/2.3.4/abacusai-app-2.3.4-el8.x86_64.rpm ]]
    [ ! -e abacus-api ]
    run env EPM_OPTIONS="--latest --print-url" DESKTOP_VERSION=null sh recipes/abacusai-desktop.sh --run
    [ "$status" -ne 0 ]
}

@test "cisco-secure-client has direct links for recorded catalog versions" {
    for version in 5.1.19.1862 5.1.21.2728; do
        run env CATALOG="$version" sh recipes/cisco-secure-client.sh --run
        [ "$status" -eq 0 ]
        [[ "${lines[-1]}" == https://static.elisa.com/v2/image/*/cisco-secure-client-linux64-"$version"-predeploy-deb-k9.tgz ]]
    done
    [ ! -e elisa-requested ]
}

@test "cisco-secure-client matches new catalog releases exactly and only sorts for latest" {
    run env CATALOG=5.1.23.1 sh recipes/cisco-secure-client.sh --run
    [ "$status" -eq 0 ]
    [[ "${lines[-1]}" == */cisco-secure-client-linux64-5.1.23.1-predeploy-deb-k9.tgz ]]
    run env EPM_OPTIONS="--latest --print-url" sh recipes/cisco-secure-client.sh --run
    [ "$status" -eq 0 ]
    [[ "${lines[-1]}" == */cisco-secure-client-linux64-5.1.24.1-predeploy-deb-k9.tgz ]]
    run sh recipes/cisco-secure-client.sh --run 5.1.23
    [ "$status" -ne 0 ]
    [[ "$output" == *"No public download"* ]]
}

@test "jdownloader2 prints the fixed JAR URL and uses the catalog date without the web page" {
    run env EPM_OPTIONS="--latest --print-url" sh recipes/jdownloader2.sh --run
    [ "$status" -eq 0 ]
    [ "${lines[-1]}" = "https://installer.jdownloader.org/JDownloader.jar" ]
    run env EPM_OPTIONS="" CATALOG=20261130 sh recipes/jdownloader2.sh --run
    [ "$status" -eq 0 ]
    [[ "${lines[-1]}" == *"jdownloader2 https://installer.jdownloader.org/JDownloader.jar 20261130" ]]
    [ ! -e jd-requested ]
}

@test "jdownloader2 only fetches the page head for latest and requires a version date" {
    export EPM_OPTIONS=--latest
    run sh recipes/jdownloader2.sh --run
    [ "$status" -ne 0 ]
    [ -e jd-requested ]
    [ ! -e pack-requested ]
    run env JD_HEAD='<meta name="date" content="2026-11-30T16:32:19+0100" />' sh recipes/jdownloader2.sh --run
    [ "$status" -eq 0 ]
    [[ "${lines[-1]}" == *"JDownloader.jar 20261130" ]]
}

@test "vintasoft uses the cache key directly for known versions without running install in print mode" {
    run env CATALOG=15.5.2 sh recipes/vintasoft-web-twain-service.sh --run
    [ "$status" -eq 0 ]
    [ "${lines[-1]}" = "https://www.vintasoft.com/zip/VintasoftWebTwainService-15.5.2.rpm" ]
    [ ! -e install-requested ]
    run env EPM_OPTIONS="" sh recipes/vintasoft-web-twain-service.sh --run 15.5.1
    [ "$status" -eq 0 ]
    [[ "$output" == *"install --scripts https://www.vintasoft.com/zip/VintasoftWebTwainService-15.5.1.rpm"* ]]
    [ ! -e vinta-requested ]
}

@test "vintasoft never installs an empty or failed latest lookup" {
    export EPM_OPTIONS=--latest
    run sh recipes/vintasoft-web-twain-service.sh --run
    [ "$status" -ne 0 ]
    [ -e vinta-requested ]
    export VINTA_URL=https://www.vintasoft.com/zip/VintasoftWebTwainService-15.5.3.rpm
    run env VINTA_STATUS=1 sh recipes/vintasoft-web-twain-service.sh --run
    [ "$status" -ne 0 ]
    [ ! -e install-requested ]
    run env EPM_OPTIONS="--latest --print-url" sh recipes/vintasoft-web-twain-service.sh --run
    [ "$status" -eq 0 ]
    [ "${lines[-1]}" = "$VINTA_URL" ]
    [ ! -e install-requested ]
}

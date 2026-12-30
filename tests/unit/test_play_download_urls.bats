#!/usr/bin/env bats

setup() {
    cd "$BATS_TEST_TMPDIR"
    ln -s "$BATS_TEST_DIRNAME/../../play.d" play
    # Keep common.sh from finding the checkout's epm ahead of the test stub.
    mkdir recipes
    ln -s "$PWD"/play/{common,common-outformat,cursor-agent,realvnc-viewer,trainchinese}.sh recipes/
    export PATH="$PWD:$PATH" SYSTEMARCH=x86_64 EPM_OPTIONS=--print-url EPMVERSION=3.64.77
    export EGET_IPFS_DB="$PWD/db"
    cat > epm <<'STUB'
#!/bin/sh
case "$*" in
    "tool eget -q -O- "*/app-versions/*) echo "$CATALOG 1" ;;
    "print info -a") echo "$SYSTEMARCH" ;;
    "print info -p") echo "$PKGFORMAT" ;;
    "install "*) touch install-requested; echo "$*" ;;
    "--quiet tool eget -q -O- https://cursor.com/install")
        touch installer-requested
        echo 'DOWNLOAD_URL="https://downloads.cursor.com/lab/2026.12.29-c9d2c23/${OS}/${ARCH}/agent-cli-package.tar.gz"' ;;
    *) exit 1 ;;
esac
STUB
    chmod +x epm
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

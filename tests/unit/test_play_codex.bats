#!/usr/bin/env bats

setup() {
    local repo="$BATS_TEST_DIRNAME/../.."
    cd "$BATS_TEST_TMPDIR"
    ln -s "$repo/play.d/"{codex,common,common-outformat}.sh .
    export PATH="$PWD:$PATH" SYSTEMARCH=x86_64 EPM_OPTIONS=--print-url EPMVERSION=3.64.77
    export RELEASE_URL=https://github.com/openai/codex/releases/download
    export ASSET=codex-package-x86_64-unknown-linux-musl.tar.gz
    cat > epm <<'STUB'
#!/bin/sh
case "$*" in
    "tool eget -q -O- "*/app-versions/codex-preview) echo "0 1" ;;
    "tool eget -q -O- "*/app-versions/codex*) echo "0.180.0 1" ;;
    "print info -a") echo "$SYSTEMARCH" ;;
    "--quiet tool eget -q -O- https://api.github.com/repos/openai/codex/releases") echo '[]' ;;
    "--inscript --quiet tool json -b")
        cat >/dev/null
        echo "[0,\"browser_download_url\"] \"$RELEASE_URL/rust-v0.180.0/$ASSET\""
        echo "[1,\"browser_download_url\"] \"$RELEASE_URL/rust-v0.181.0-alpha.34/$ASSET\""
        ;;
    *) exit 1 ;;
esac
STUB
    chmod +x epm
}

@test "codex preview resolves a prerelease when the catalog contains zero" {
    run sh ./codex.sh --run preview
    [ "$status" -eq 0 ]
    [ "${lines[-1]}" = "$RELEASE_URL/rust-v0.181.0-alpha.34/$ASSET" ]
}

@test "codex stable, voice and explicit versions keep their release URLs" {
    for variant in '' voice; do
        run sh ./codex.sh --run "$variant"
        [ "${lines[-1]}" = "$RELEASE_URL/rust-v0.180.0/$ASSET" ]
    done
    run sh ./codex.sh --run 0.179.0
    [ "${lines[-1]}" = "$RELEASE_URL/rust-v0.179.0/$ASSET" ]
}

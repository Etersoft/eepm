#!/usr/bin/env bats

setup() {
    repo="$BATS_TEST_DIRNAME/../.."
    export PATH="$repo/bin:$PATH"
    cd "$BATS_TEST_TMPDIR"
}

@test "Affinity keeps the release part of a hyphenated play version" {
    run epm play --print-url affinity=3.3.3-7
    [ "$status" -eq 0 ]
    [ "${lines[-1]}" = "https://github.com/ryzendew/Linux-Affinity-Installer/releases/download/3.3.3-7/Affinity-3.3.3-7-x86_64.AppImage" ]
}

@test "Affinity converts an RPM-style plus version for the upstream URL" {
    run epm play --print-url affinity=3.3.3+7
    [ "$status" -eq 0 ]
    [ "${lines[-1]}" = "https://github.com/ryzendew/Linux-Affinity-Installer/releases/download/3.3.3-7/Affinity-3.3.3-7-x86_64.AppImage" ]
}

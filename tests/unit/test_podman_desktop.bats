#!/usr/bin/env bats

setup() {
    recipe="$BATS_TEST_TMPDIR/podman-desktop.sh"
    cp "$BATS_TEST_DIRNAME/../../play.d/podman-desktop.sh" "$recipe"
    export arch=amd64
    repo=https://github.com/podman-desktop/podman-desktop
    cat > "$BATS_TEST_TMPDIR/common.sh" <<'STUB'
epm() { echo "$arch"; }
is_version_older() {
    [ "$1" != "$2" ] && [ "$(printf '%s\n' "$1" "$2" | sort -V | head -1)" = "$1" ]
}
get_github_url() { echo "$1 $2"; }
install_pkgurl() { echo "$PKGURL"; }
STUB
}

@test "podman-desktop selects the current x64 archive for latest" {
    run sh "$recipe" --run '*'
    [ "$status" -eq 0 ]
    [ "$output" = "$repo podman-desktop-*-x64.tar.gz" ]
}

@test "podman-desktop uses the x64 suffix starting with 1.25.0" {
    run sh "$recipe" --run 1.24.2
    [ "$status" -eq 0 ]
    [ "$output" = "$repo/releases/download/v1.24.2/podman-desktop-1.24.2.tar.gz" ]
    run sh "$recipe" --run 1.25.0
    [ "$status" -eq 0 ]
    [ "$output" = "$repo/releases/download/v1.25.0/podman-desktop-1.25.0-x64.tar.gz" ]
}

@test "podman-desktop keeps the arm64 suffix for latest and older releases" {
    export arch=arm64
    run sh "$recipe" --run '*'
    [ "$status" -eq 0 ]
    [ "$output" = "$repo podman-desktop-*-arm64.tar.gz" ]
    run sh "$recipe" --run 1.24.2
    [ "$status" -eq 0 ]
    [ "$output" = "$repo/releases/download/v1.24.2/podman-desktop-1.24.2-arm64.tar.gz" ]
}

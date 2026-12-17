#!/usr/bin/env bats

setup() {
    cd "$BATS_TEST_TMPDIR"
    repo="$BATS_TEST_DIRNAME/../.."
    cp "$repo/play.d/orca-ide.sh" .
    cat > common.sh <<'SH'
epm() {
    case "$3" in
        -p) echo "$format" ;;
        -a) echo "$arch" ;;
        --debian-arch) echo "$debarch" ;;
    esac
}
get_github_url() { echo "$1 $2"; }
install_pkgurl() { echo "$PKGURL"; }
SH
    base=https://github.com/stablyai/orca
}

@test "Orca IDE selects the native package for a pinned release" {
    run env format=rpm arch=x86_64 ./orca-ide.sh --run 1.4.312
    [ "$output" = "$base/releases/download/v1.4.312/orca-ide-1.4.312.x86_64.rpm" ]
    run env format=deb debarch=arm64 ./orca-ide.sh --run 1.4.312
    [ "$output" = "$base/releases/download/v1.4.312/orca-ide_1.4.312_arm64.deb" ]
}

@test "Orca IDE matches the latest release by package format and architecture" {
    run env format=rpm arch=aarch64 ./orca-ide.sh --run '*'
    [ "$output" = "$base orca-ide-*.aarch64.rpm" ]
    run env format=deb debarch=amd64 ./orca-ide.sh --run '*'
    [ "$output" = "$base orca-ide_*_amd64.deb" ]
}

@test "Orca IDE links its CLI launcher without taking over the screen reader command" {
    mkdir -p opt/Orca/resources/bin
    koffi=/opt/Orca/resources/node_modules/@koromix/koffi-linux-x64/musl_x64
    mkdir -p ".$koffi"
    touch opt/Orca/resources/bin/orca-ide opt/Orca/chrome-sandbox
    chmod +x opt/Orca/resources/bin/orca-ide
    printf 'Distribution: ALT\n%%files\n' > package.spec
    run "$repo/repack.d/orca-ide.sh" "$PWD" "$PWD/package.spec"
    [ "$status" -eq 0 ]
    [ "$(readlink usr/bin/orca-ide)" = /opt/Orca/resources/bin/orca-ide ]
    [ ! -L usr/bin/orca ]
    [ -u opt/Orca/chrome-sandbox ]
    grep -Fx "$koffi" .eepm_ignore_lib_path
    grep -Fx /opt/Orca/resources/orcad-template/targets .eepm_ignore_lib_path
}

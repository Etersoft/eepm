#!/usr/bin/env bats

setup() {
    cd "$BATS_TEST_TMPDIR"
    cp "$BATS_TEST_DIRNAME"/../../play.d/bothub-code-*.sh .
    cat >common.sh <<'SH'
epm() {
    case "$3" in
        -a) echo "$arch_name" ;;
        *) return 1 ;;
    esac
}
get_github_tag() { echo 1.0.5; }
install_pack_pkgurl() { echo "$PKGNAME $PKGURL"; }
install_pkgurl() { echo "$PKGNAME $PKGURL"; }
SH
    base=https://github.com/bothubcode/Code/releases/download
}

@test "BotHub Code CLI selects the baseline x64 and native arm64 archives" {
    run env arch_name=x86_64 ./bothub-code-cli.sh --run 1.0.4
    [ "$output" = "bothub-code-cli $base/v1.0.4/bothub-code-linux-x64-baseline.tar.gz" ]
    run env arch_name=aarch64 ./bothub-code-cli.sh --run '*'
    [ "$output" = "bothub-code-cli $base/v1.0.5/bothub-code-linux-arm64.tar.gz" ]
}

@test "BotHub Code desktop uses the upstream package name and DEB for repacking" {
    run ./bothub-code-desktop.sh --run '*'
    [ "$output" = "bothub-code $base/v1.0.5/bothub-code-desktop-linux-amd64.deb" ]
    run ./bothub-code-desktop.sh --run 1.0.4
    [ "$output" = "bothub-code $base/v1.0.4/bothub-code-desktop-linux-amd64.deb" ]
}

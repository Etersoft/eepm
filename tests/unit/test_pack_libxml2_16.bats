#!/usr/bin/env bats

setup() {
    cd "$BATS_TEST_TMPDIR"
    export PATH="$PWD:$PATH" TMPDIR="$PWD" ARCH=x86_64
    export COMMIT_ID="$(printf '%064d' 1)"
    printf 'GPGKey=%s\n' "$(echo key | base64)" > flathub.flatpakrepo
    cat > epm <<'STUB'
#!/bin/sh
case "$*" in
    "assure ostree"|"tool which "*) exit 0 ;;
    "print info -a") echo "$ARCH" ;;
    "tool eget -O "*"/refs/heads/runtime/org.gnome.Platform/$ARCH/49") echo "$COMMIT_ID" > "$4" ;;
    "tool erc pack "*) touch "$4" ;;
    *) exit 1 ;;
esac
STUB
    cat > ostree <<'STUB'
#!/bin/sh
case "$1" in
    init|remote) exit 0 ;;
    pull)
        echo "$*" >> pulls
        case "$*" in
            *"--http-header=User-Agent=EPM "*" flathub $COMMIT_ID") ;;
            *) exit 1 ;;
        esac
        [ -z "$FAIL_PULL" ] ;;
    ls) echo "libxml2.so.16 -> libxml2.so.16.0.6" ;;
    cat)
        case "$4" in
            /files/manifest.json) printf '%s\n' '"name": "components/libxml2.bst"' '"version": "2.14.6"' '"sources": []' ;;
            */libxml2.so.16.0.6) echo library ;;
            *) exit 1 ;;
        esac ;;
    *) exit 1 ;;
esac
STUB
    chmod +x epm ostree
}

@test "libxml2 uses EPM for both Flathub pulls of one runtime commit" {
    run sh "$BATS_TEST_DIRNAME/../../pack.d/libxml2_16.sh" flathub.flatpakrepo result
    [ "$status" -eq 0 ]
    [ "$(wc -l <pulls)" -eq 2 ]
    grep -F -- "--subpath=/files/lib/x86_64-linux-gnu/libxml2.so.16 " pulls
    grep -F -- "--subpath=/files/lib/x86_64-linux-gnu/libxml2.so.16.0.6 --subpath=/files/manifest.json" pulls
    [ -s usr/lib64/libxml2.so.16 ]
    [ "$(cat result)" = "$PWD/libxml2_16-2.14.6.tar" ]
}

@test "libxml2 stops after a failed pull without packing a partial runtime" {
    run env ARCH=aarch64 FAIL_PULL=1 sh "$BATS_TEST_DIRNAME/../../pack.d/libxml2_16.sh" flathub.flatpakrepo result
    [ "$status" -ne 0 ]
    [ "$(wc -l <pulls)" -eq 1 ]
    grep -F -- "--subpath=/files/lib/aarch64-linux-gnu/libxml2.so.16 " pulls
    [ ! -e result ]
}

run_play() {
    mkdir -p recipes
    ln -sf "$BATS_TEST_DIRNAME"/../../play.d/{common,common-outformat,libxml2_16}.sh recipes/
    export SYSTEMARCH=x86_64 EPMVERSION=3.64.77
    cat > epm <<'STUB'
#!/bin/sh
case "$*" in
    "print info -e") echo "$DISTRO" ;;
    "install libxml2_16") touch native; exit "${INSTALL_STATUS:-0}" ;;
    "play libicu77") touch icu ;;
    "pack "*) touch packed ;;
    *) exit 1 ;;
esac
STUB
    sh recipes/libxml2_16.sh --run
}

@test "libxml2 uses the Sisyphus package without falling back after a failed transaction" {
    export DISTRO=ALTLinux/Sisyphus EPM_OPTIONS=--latest INSTALL_STATUS=1
    run run_play
    [ "$status" -eq 1 ]
    [ -e native ]
    [ ! -e packed ]
    [ ! -e icu ]
    export INSTALL_STATUS=0
    run run_play
    [ "$status" -eq 0 ]
    [ ! -e packed ]
}

@test "p11 uses the Flathub descriptor and URL lookup never installs ICU or OSTree" {
    export DISTRO=ALTLinux/p11 EPM_OPTIONS="--latest --print-url"
    run run_play
    [ "$status" -eq 0 ]
    [ "${lines[-1]}" = "https://dl.flathub.org/repo/flathub.flatpakrepo" ]
    [ ! -e native ]
    [ ! -e icu ]
    [ ! -e packed ]
    export EPM_OPTIONS=--latest
    run run_play
    [ "$status" -eq 0 ]
    [ -e packed ]
    [ ! -e native ]
}

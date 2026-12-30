#!/usr/bin/env bats

setup() {
    cd "$BATS_TEST_TMPDIR"
    mkdir recipes
    ln -s "$BATS_TEST_DIRNAME"/../../play.d/common-outformat.sh recipes/
    # Keep both the private and system library checks independent of the host.
    for recipe in common webex; do
        sed 's|/usr/lib64/ffmpeg7/|./ffmpeg7/|g' "$BATS_TEST_DIRNAME/../../play.d/$recipe.sh" > "recipes/$recipe.sh"
    done
    echo 'is_soname_present() { return 1; }' >> recipes/common.sh
    export PATH="$PWD:$PATH" SYSTEMARCH=x86_64 EPMVERSION=3.64.77 EPM_OPTIONS=""
    cat > epm <<'STUB'
#!/bin/sh
case "$*" in
    "print info -p") echo "${FORMAT:-rpm}" ;;
    "print info -e") echo ALTLinux/Sisyphus ;;
    "status --installable "*) exit "${MISSING:-1}" ;;
    "play ffmpeg7") echo ffmpeg7 >> calls; exit "${FAIL:-0}" ;;
    "play "*) echo unexpected >> calls; exit 1 ;;
    "install "*) echo app >> calls ;;
    *) exit 1 ;;
esac
STUB
    chmod +x epm
}

@test "Webex installs only ffmpeg7 if system codecs are unavailable" {
    run sh recipes/webex.sh --run '*'
    [ "$status" -eq 0 ]
    [ "$(cat calls)" = $'ffmpeg7\napp' ]
    : >calls
    run env FAIL=1 sh recipes/webex.sh --run '*'
    [ "$status" -ne 0 ]
    [ "$(cat calls)" = ffmpeg7 ]
}

@test "Webex skips extra codecs for system providers, DEB and non-install operations" {
    run env MISSING=0 sh recipes/webex.sh --run '*'
    [ "$status" -eq 0 ]
    [ "$(cat calls)" = app ]
    : >calls
    run env FORMAT=deb sh recipes/webex.sh --run '*'
    [ "$status" -eq 0 ]
    [ "$(cat calls)" = app ]
    for option in --download-only --save-only --dry-run --nodeps; do
        : >calls
        run env EPM_OPTIONS="$option" sh recipes/webex.sh --run '*'
        [ "$status" -eq 0 ]
        [ "$(cat calls)" = app ]
    done
    : >calls
    run env EPM_OPTIONS=--print-url sh recipes/webex.sh --run '*'
    [ "$status" -eq 0 ]
    [[ "${lines[-1]}" == */Webex.rpm ]]
    [ ! -s calls ]
}

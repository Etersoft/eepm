#!/usr/bin/env bats

setup() {
    cd "$BATS_TEST_TMPDIR"
    mkdir recipes
    ln -s "$BATS_TEST_DIRNAME"/../../play.d/common-outformat.sh recipes/
    # Keep both the private and system library checks independent of the host.
    for recipe in common webex space-client; do
        sed 's|/usr/lib64/ffmpeg7/|./ffmpeg7/|g' "$BATS_TEST_DIRNAME/../../play.d/$recipe.sh" > "recipes/$recipe.sh"
    done
    echo 'is_soname_present() { return 1; }' >> recipes/common.sh
    export PATH="$PWD:$PATH" SYSTEMARCH=x86_64 EPMVERSION=3.64.77 EPM_OPTIONS=""
    cat > epm <<'STUB'
#!/bin/sh
case "$*" in
    "print info -p") echo "${FORMAT:-rpm}" ;;
    "print info -e") echo "${SYSTEM:-ALTLinux/Sisyphus}" ;;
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

@test "Space Client uses the same private FFmpeg 7 fallback on Sisyphus" {
    run sh recipes/space-client.sh --run 3.8.3.1270
    [ "$status" -eq 0 ]
    [ "$(cat calls)" = $'ffmpeg7\napp' ]
    : >calls
    run env FAIL=1 sh recipes/space-client.sh --run 3.8.3.1270
    [ "$status" -ne 0 ]
    [ "$(cat calls)" = ffmpeg7 ]
}

@test "Space Client skips private codecs on p11 and for downloads" {
    run env SYSTEM=ALTLinux/p11 sh recipes/space-client.sh --run 3.8.3.1270
    [ "$status" -eq 0 ]
    [ "$(cat calls)" = app ]
    : >calls
    run env EPM_OPTIONS=--download-only sh recipes/space-client.sh --run 3.8.3.1270
    [ "$status" -eq 0 ]
    [ "$(cat calls)" = app ]
}

@test "both applications reuse an installed private FFmpeg 7 set" {
    mkdir ffmpeg7
    touch ffmpeg7/lib{avformat.so.61,avcodec.so.61,avutil.so.59,swresample.so.5,swscale.so.8}
    for app in webex space-client; do
        : >calls
        run sh recipes/"$app".sh --run 3.8.3.1270
        [ "$status" -eq 0 ]
        [ "$(cat calls)" = app ]
    done
}

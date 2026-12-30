#!/usr/bin/env bats

setup() {
    cd "$BATS_TEST_TMPDIR"
    mkdir recipes
    ln -s "$BATS_TEST_DIRNAME"/../../play.d/{common,common-outformat,lycheeslicer}.sh recipes/
    export PATH="$PWD:$PATH" SYSTEMARCH=x86_64 EPM_OPTIONS=--print-url EPMVERSION=3.64.77
    cat > epm <<'STUB'
#!/bin/sh
echo "$*" >> calls
case "$*" in
    "status --installed libstdc++"*) exit 0 ;;
    "--inscript print compare version 7."*) echo -1 ;;
    "--inscript print compare version 8."*) echo 1 ;;
    "tool eget -O- https://lychee.co/download-lychee-slicer") echo '{"version":"8.0.8"}' ;;
    "tool eget -q -O- "*/app-versions/lycheeslicer) echo "7.6.6 1" ;;
    "print info -s") echo alt ;;
    "print info -p") echo rpm ;;
    "assure unsquashfs squashfs-tools"|"pack "*) exit 0 ;;
    *) exit 1 ;;
esac
STUB
    chmod +x epm
}

@test "Lychee Slicer retains the DEB for 7 and selects the Linux AppImage for 8" {
    run sh recipes/lycheeslicer.sh --run
    [ "$status" -eq 0 ]
    [[ "${lines[-1]}" == */LycheeSlicer-7.6.6.deb ]]
    run env EPM_OPTIONS="--latest --print-url" sh recipes/lycheeslicer.sh --run
    [ "$status" -eq 0 ]
    [[ "${lines[-1]}" == */LycheeSlicer-8.0.8-linux-x86_64.AppImage ]]
    run sh recipes/lycheeslicer.sh --run 8.0.7
    [ "$status" -eq 0 ]
    [[ "${lines[-1]}" == */LycheeSlicer-8.0.7-linux-x86_64.AppImage ]]
    ! grep -E '^(assure|play|install|pack) ' calls
}

@test "Lychee Slicer 8 packs the new format without the legacy ICU dependency" {
    run env EPM_OPTIONS="" sh recipes/lycheeslicer.sh --run 8.0.8
    [ "$status" -eq 0 ]
    grep -Eq '^pack .*lycheeslicer .*/LycheeSlicer-8.0.8-linux-x86_64.AppImage 8.0.8$' calls
    ! grep -q libicu56 calls
}

@test "Lychee Slicer AppImage retains the lowercase package identity" {
    echo data > LycheeSlicer-8.0.8-linux-x86_64.AppImage
    run sh "$BATS_TEST_DIRNAME/../../pack.d/lycheeslicer.sh" "$PWD/LycheeSlicer-8.0.8-linux-x86_64.AppImage" "$PWD/result" 8.0.8
    [ "$status" -eq 0 ]
    [ "$(cat result)" = "$PWD/lycheeslicer-8.0.8.AppImage" ]
    [ -s lycheeslicer-8.0.8.AppImage ]
}

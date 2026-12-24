#!/usr/bin/env bats

@test "waywallen-kde repacks the upstream org.waywallen.kde archive layout" {
    local root="$BATS_TEST_TMPDIR/root"
    local spec="$BATS_TEST_TMPDIR/package.spec"
    local target=/usr/share/plasma/wallpapers/org.waywallen.kde
    mkdir -p "$root/org.waywallen.kde/contents/ui"
    printf '{}\n' > "$root/org.waywallen.kde/metadata.json"
    touch "$root/org.waywallen.kde/contents/ui/main.qml"
    printf '%s\n' 'Distribution: EEPM' '%files' \
        '%dir "/org.waywallen.kde"' \
        '%dir "/org.waywallen.kde/contents"' \
        '%dir "/org.waywallen.kde/contents/ui"' \
        '"/org.waywallen.kde/contents/ui/main.qml"' \
        '"/org.waywallen.kde/metadata.json"' > "$spec"

    run bash "$BATS_TEST_DIRNAME/../../repack.d/waywallen-kde.sh" "$root" "$spec"
    [ "$status" -eq 0 ]
    [ -f "$root$target/metadata.json" ]
    [ -f "$root$target/contents/ui/main.qml" ]
    grep -Fx "%dir \"$target\"" "$spec"
    grep -Fx "\"$target/metadata.json\"" "$spec"
    grep -Fq 'Requires: waywallen' "$spec"
}

@test "waywallen-kde repacks the archive wrapped by erc" {
    local root="$BATS_TEST_TMPDIR/root"
    local spec="$BATS_TEST_TMPDIR/package.spec"
    local target=/usr/share/plasma/wallpapers/org.waywallen.kde
    local source=waywallen-kde-0.4.10-x86_64
    mkdir -p "$root/$source/contents/ui"
    printf '{}\n' > "$root/$source/metadata.json"
    touch "$root/$source/contents/ui/main.qml"
    printf '%s\n' 'Distribution: EEPM' '%files' \
        "%dir \"/$source\"" \
        '%dir "/waywallen-kde-0.4.10-x86_64/contents"' \
        '%dir "/waywallen-kde-0.4.10-x86_64/contents/ui"' \
        '"/waywallen-kde-0.4.10-x86_64/contents/ui/main.qml"' \
        '"/waywallen-kde-0.4.10-x86_64/metadata.json"' > "$spec"

    run bash "$BATS_TEST_DIRNAME/../../repack.d/waywallen-kde.sh" "$root" "$spec"
    [ "$status" -eq 0 ]
    [ -f "$root$target/metadata.json" ]
    [ -f "$root$target/contents/ui/main.qml" ]
    grep -Fx "%dir \"$target\"" "$spec"
    grep -Fx "\"$target/metadata.json\"" "$spec"
    grep -Fq 'Requires: waywallen' "$spec"
}

@test "waywallen-gnome repacks the flat upstream archive layout" {
    local root="$BATS_TEST_TMPDIR/root"
    local spec="$BATS_TEST_TMPDIR/package.spec"
    local target=/usr/share/gnome-shell/extensions/org.waywallen.gnome@waywallen.io
    mkdir -p "$root/lib/girepository-1.0" "$root/renderer"
    printf '{"uuid": "org.waywallen.gnome@waywallen.io"}\n' > "$root/metadata.json"
    touch "$root/lib/girepository-1.0/Waywallen-1.0.typelib" "$root/renderer/renderer.js"
    printf '%s\n' 'Distribution: EEPM' '%files' \
        '%dir "/lib"' \
        '%dir "/lib/girepository-1.0"' \
        '"/lib/girepository-1.0/Waywallen-1.0.typelib"' \
        '%dir "/renderer"' \
        '"/renderer/renderer.js"' \
        '"/metadata.json"' > "$spec"

    run bash "$BATS_TEST_DIRNAME/../../repack.d/waywallen-gnome.sh" "$root" "$spec"
    [ "$status" -eq 0 ]
    [ ! -e "$root/metadata.json" ]
    [ ! -e "$root/lib" ]
    [ -f "$root$target/metadata.json" ]
    [ -f "$root$target/lib/girepository-1.0/Waywallen-1.0.typelib" ]
    [ -f "$root$target/renderer/renderer.js" ]
    grep -Fx "%dir $target" "$spec"
    grep -Fx "%dir \"$target/lib\"" "$spec"
    grep -Fx "\"$target/metadata.json\"" "$spec"
    ! grep -Fq '"/lib' "$spec"
    grep -Fq 'Requires: waywallen' "$spec"
}

@test "waywallen-gnome repacks the archive wrapped by erc" {
    local root="$BATS_TEST_TMPDIR/root"
    local spec="$BATS_TEST_TMPDIR/package.spec"
    local target=/usr/share/gnome-shell/extensions/org.waywallen.gnome@waywallen.io
    local source=waywallen-gnome-0.4.10-x86_64
    mkdir -p "$root/$source/lib/girepository-1.0" "$root/$source/renderer"
    printf '{"uuid": "org.waywallen.gnome@waywallen.io"}\n' > "$root/$source/metadata.json"
    touch "$root/$source/lib/girepository-1.0/Waywallen-1.0.typelib" "$root/$source/renderer/renderer.js"
    printf '%s\n' 'Distribution: EEPM' '%files' \
        "%dir \"/$source\"" \
        "%dir \"/$source/lib\"" \
        "%dir \"/$source/lib/girepository-1.0\"" \
        "\"/$source/lib/girepository-1.0/Waywallen-1.0.typelib\"" \
        "%dir \"/$source/renderer\"" \
        "\"/$source/renderer/renderer.js\"" \
        "\"/$source/metadata.json\"" > "$spec"

    run bash "$BATS_TEST_DIRNAME/../../repack.d/waywallen-gnome.sh" "$root" "$spec"
    [ "$status" -eq 0 ]
    [ ! -e "$root/$source" ]
    [ -f "$root$target/metadata.json" ]
    [ -f "$root$target/lib/girepository-1.0/Waywallen-1.0.typelib" ]
    [ -f "$root$target/renderer/renderer.js" ]
    grep -Fx "%dir \"$target/lib\"" "$spec"
    grep -Fx "\"$target/metadata.json\"" "$spec"
    ! grep -Fq "\"/$source" "$spec"
    grep -Fq 'Requires: waywallen' "$spec"
}

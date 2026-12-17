#!/usr/bin/env bats

setup() {
    repo="$BATS_TEST_DIRNAME/../.."
    export PATH="$repo/bin:$PATH"
    cd "$BATS_TEST_TMPDIR"
}

@test "Telemost uses the upstream lowercase AppImage URL for a pinned version" {
    run epm play --print-url telemost=1.3.7
    [ "$status" -eq 0 ]
    [[ "$output" == *"https://github.com/Miron200683/telemost/releases/download/v1.3.7/Yandex-Telemost-1.3.7-x86_64.appimage" ]]
}

@test "Telemost passes the versioned image to the generic AppImage repacker" {
    image=Yandex-Telemost-1.3.7-x86_64.appimage
    echo test > "$image"
    run "$repo/pack.d/telemost.sh" "$PWD/$image" "$PWD/result"
    [ "$status" -eq 0 ]
    [ "$(cat result)" = "$PWD/telemost-1.3.7-x86_64.AppImage" ]
    [ -s "$(cat result)" ]
}

@test "Telemost installs a separate desktop entry and keeps the Electron sandbox enabled" {
    desktop=/usr/share/applications/yandex-telemost.desktop
    mkdir -p usr/share/applications usr/bin
    printf 'Exec=telemost --no-sandbox %%U\n' > ".$desktop"
    printf '#!/bin/sh\nexec ./AppRun "$@"\n' > usr/bin/telemost
    printf '%%files\n%s\n' "$desktop" > package.spec
    run "$repo/repack.d/telemost.sh" "$PWD" "$PWD/package.spec"
    [ "$status" -eq 0 ]
    [ ! -e ".$desktop" ]
    grep -Fx 'Exec=telemost %U' usr/share/applications/telemost.desktop
    grep -F 'TELEMOST_DESKTOP_ID=telemost.desktop' usr/bin/telemost
    grep -F 'TELEMOST_LAUNCHER=/usr/bin/telemost' usr/bin/telemost
}

@test "Mostik uses the standard Linux AppImage for a pinned version" {
    run epm play --print-url mostik=0.10.1
    [ "$status" -eq 0 ]
    [[ "$output" == *"https://github.com/mostik-dev/Mostik/releases/download/v0.10.1/Mostik_linux_amd64.AppImage" ]]
}

@test "Mostik passes the release version to the generic AppImage repacker" {
    image=Mostik_linux_amd64.AppImage
    echo test > "$image"
    run "$repo/pack.d/mostik.sh" "$PWD/$image" "$PWD/result" 0.10.1
    [ "$status" -eq 0 ]
    [ "$(cat result)" = "$PWD/mostik-0.10.1.AppImage" ]
    [ -s "$(cat result)" ]
}

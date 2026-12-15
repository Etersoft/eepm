#!/usr/bin/env bats

setup() {
    collector="$BATS_TEST_DIRNAME/../collect-play-urls.py"
    play="$BATS_TEST_TMPDIR/play.d"
    mkdir "$play"
    export EGET_IPFS_API=test
    export PATH="$BATS_TEST_TMPDIR:$PATH"
    db="$BATS_TEST_TMPDIR/db"
    touch "$db"
}

@test "collect play URLs: include legacy builds on any host" {
    run "$collector" code telegram onlyoffice xnview
    [ "$status" = 0 ]
    [[ "$output" == *"/1.106.3/linux-rpm-x64/stable"* ]]
    [[ "$output" == *"/v4.5.1/tsetup.4.5.1.tar.xz"* ]]
    [[ "$output" == *"/v4.9.5/tsetup.4.9.5.tar.xz"* ]]
    [[ "$output" == *"/v7.3.3/onlyoffice-desktopeditors_amd64.deb"* ]]
    [[ "$output" == *"/XnView_MP-1.11.7-linux-x64.deb"* ]]
}

@test "collect play URLs: ignore comments and dynamic expressions without executing scripts" {
    cat > "$play/example.sh" <<'SCRIPT'
# PKGURL=https://example.org/comment
VERSION=2.3
PKGURL="https://example.org/app-${VERSION}.rpm"
PKGURL="https://example.org/app-2.3.rpm"
PKGURL="https://example.org/$unknown.deb"
PKGURL="$(touch "$BATS_TEST_TMPDIR/executed")"
SCRIPT
    run "$collector" --play-dir "$play"
    [ "$status" = 0 ]
    [ "$output" = "https://example.org/app-2.3.rpm" ]
    [ ! -e "$BATS_TEST_TMPDIR/executed" ]
}

@test "collect play URLs: keep both addresses, skip duplicates and discard failed downloads" {
    echo 'PKGURL=https://example.org/app' > "$play/example.sh"
    cat > "$BATS_TEST_TMPDIR/epm" <<'SCRIPT'
#!/bin/sh
echo called >> "$BATS_TEST_TMPDIR/calls"
echo package > app.rpm
printf 'https://cdn.example.org/app.rpm Qm%044d app.rpm\n' 1 | tr 0 1 > "$EGET_IPFS_DB"
[ "$3" = https://example.org/app ]
SCRIPT
    chmod +x "$BATS_TEST_TMPDIR/epm"
    "$collector" --play-dir "$play" --db "$db" --add
    "$collector" --play-dir "$play" --db "$db" --add
    [ "$(wc -l < "$BATS_TEST_TMPDIR/calls")" = 1 ]
    grep -q '^https://example.org/app ' "$db"
    grep -q '^https://cdn.example.org/app.rpm ' "$db"
    echo 'PKGURL=https://example.org/broken' >> "$play/example.sh"
    run "$collector" --play-dir "$play" --db "$db" --add
    [ "$status" = 1 ]
    [ "$(wc -l < "$db")" = 2 ]
}

@test "collect play URLs: match the vendor's CPU and package combinations" {
    run "$collector" thinlinc-client zoom
    [ "$status" = 0 ]
    [ "${#lines[@]}" = 8 ]
    [[ "$output" == *"4.20.0-4284.armv7hl.rpm"* ]]
    [[ "$output" == *"4.20.0-4284_armhf.deb"* ]]
    [[ "$output" == *"4.21.0-4588_arm64.deb"* ]]
    [[ "$output" == *"4.21.0-4588.aarch64.rpm"* ]]
    [[ "$output" == *"zoom_i386.deb"* ]]
    [[ "$output" == *"zoom_i686.rpm"* ]]
}

@test "collect play URLs: retry failures first and preserve unrelated failures and old CIDs" {
    echo 'PKGURL=https://example.org/one' > "$play/one.sh"
    echo 'PKGURL=https://example.org/two' > "$play/two.sh"
    cat > "$BATS_TEST_TMPDIR/epm" <<'SCRIPT'
#!/bin/sh
echo "$3" >> "$BATS_TEST_TMPDIR/attempts"
[ -f "$BATS_TEST_TMPDIR/online" ] || exit 1
echo package > app.deb
printf '%s Qm%044d app.deb\n' "$3" 1 | tr 0 1 > "$EGET_IPFS_DB"
SCRIPT
    chmod +x "$BATS_TEST_TMPDIR/epm"
    echo 'https://example.org/old old-cid old.deb' > "$db"
    run "$collector" --play-dir "$play" --db "$db" --add
    [ "$status" = 1 ]
    [ "$(wc -l < "$db.failed")" = 2 ]
    touch "$BATS_TEST_TMPDIR/online"
    "$collector" --play-dir "$play" --db "$db" --add one
    [ "$(cat "$db.failed")" = https://example.org/two ]
    echo 'PKGURL=https://example.org/new' > "$play/new.sh"
    > "$BATS_TEST_TMPDIR/attempts"
    "$collector" --play-dir "$play" --db "$db" --add
    [ "$(head -1 "$BATS_TEST_TMPDIR/attempts")" = https://example.org/two ]
    [ ! -s "$db.failed" ]
    [ "$(head -1 "$db")" = 'https://example.org/old old-cid old.deb' ]
}

@test "collect play URLs: reject changed HTTP archives before pinning" {
    cat > "$play/spravki-bk.sh" <<SCRIPT
    PKGURL="http://example.org/file.zip"
    spravki_bk_checksum="sha256:$(printf '%064d' 0)"
SCRIPT
    printf '%s\n' '#!/bin/sh' 'echo bad > file.zip' > "$BATS_TEST_TMPDIR/wget"
    printf '%s\n' '#!/bin/sh' 'touch "$BATS_TEST_TMPDIR/pinned"' > "$BATS_TEST_TMPDIR/ipfs"
    chmod +x "$BATS_TEST_TMPDIR/wget" "$BATS_TEST_TMPDIR/ipfs"
    run "$collector" --play-dir "$play" --db "$db" --add
    [ "$status" = 1 ]
    [[ "$output" == *"SHA-256 mismatch"* ]]
    [ ! -e "$BATS_TEST_TMPDIR/pinned" ]
    [ ! -s "$db" ]
}

@test "collect play URLs: match the actual ThinLinc and Zoom play scripts" {
    cp "$BATS_TEST_DIRNAME"/../../play.d/{zoom,thinlinc-client}.sh "$play/"
    cat > "$play/common.sh" <<'SCRIPT'
epm() {
    case "$3" in
        -p) echo "$FORMAT" ;;
        -a|--distro-arch) echo "$ARCH" ;;
    esac
}
install_pkgurl() { echo "$PKGURL"; }
fatal() { exit 1; }
SCRIPT
    "$collector" thinlinc-client zoom > "$BATS_TEST_TMPDIR/urls"
    for arch in armhf aarch64 x86_64; do
        for format in rpm deb; do
            ARCH="$arch" FORMAT="$format" CHECKED_VERSION=4.21.0 \
                sh "$play/thinlinc-client.sh" --run 4.21.0 4588 >> "$BATS_TEST_TMPDIR/actual"
        done
    done
    ARCH=i386 FORMAT=deb sh "$play/zoom.sh" --run '*' >> "$BATS_TEST_TMPDIR/actual"
    ARCH=i586 FORMAT=rpm sh "$play/zoom.sh" --run '*' >> "$BATS_TEST_TMPDIR/actual"
    diff -u <(sort "$BATS_TEST_TMPDIR/urls") <(sort "$BATS_TEST_TMPDIR/actual")
}

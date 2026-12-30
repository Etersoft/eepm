#!/usr/bin/env bats

setup() {
    cd "$BATS_TEST_TMPDIR"
    mkdir recipes
    ln -s "$BATS_TEST_DIRNAME"/../../play.d/{common,common-outformat,opencode,opencode-desktop}.sh recipes/
    export PATH="$PWD:$PATH" BIGTMPDIR="$PWD" CASE_DIR="$PWD"
    export PKGFORMAT=deb SYSTEMARCH=x86_64 EPM_OPTIONS="" EPMVERSION=3.64.77 EGET_IPFS_DB=""
    cat > dpkg-query <<'EOF'
#!/bin/sh
[ "$*" = "-L opencode" ] || exit 1
echo /usr/bin/opencode
[ -z "$VENDOR_DESKTOP" ] || echo /usr/share/applications/ai.opencode.desktop.desktop
EOF
    cat > epm <<'EOF'
#!/bin/sh
case "$*" in
    "print info -p") echo deb ;;
    "print info --debian-arch") echo amd64 ;;
    "tool eget -q -O- "*/app-versions/opencode-desktop) echo "2.7.0 1" ;;
    "tool eget -O "*)
        echo "$5" > "$CASE_DIR/url"
        cp "$CASE_DIR/vendor.deb" "$4" ;;
    "install "*) cp "$2" "$CASE_DIR/result.deb" ;;
    *) exit 1 ;;
esac
EOF
    chmod +x dpkg-query epm
}

make_vendor_deb() {
    command -v dpkg-deb >/dev/null || skip 'requires dpkg-deb'
    mkdir -p pkg/DEBIAN pkg/usr/share/applications pkg/opt/OpenCode
    cat > pkg/DEBIAN/control <<'EOF'
Package: opencode
Version: 2.7.0
Architecture: amd64
Maintainer: Vendor <vendor@example.org>
Description: OpenCode Desktop
Depends: libc6
Replaces: opencode
EOF
    if [ "$1" = native ]; then
        mkdir -p pkg/usr/bin
        touch pkg/usr/bin/opencode
        chmod +x pkg/usr/bin/opencode
        ln -s ../../usr/bin/opencode pkg/opt/OpenCode/ai.opencode
        echo 'Exec=/usr/bin/opencode %u' > pkg/usr/share/applications/ai.opencode.desktop.desktop
        echo 'Exec=opencode %u' > pkg/usr/share/applications/opencode-desktop.desktop
    else
        touch pkg/opt/OpenCode/ai.opencode
        chmod +x pkg/opt/OpenCode/ai.opencode
        echo 'Exec=/opt/OpenCode/ai.opencode %U' > pkg/usr/share/applications/opencode-desktop.desktop
    fi
    dpkg-deb --build pkg vendor.deb
}

@test "native Desktop deb leaves the CLI package and path free" {
    make_vendor_deb native
    run sh recipes/opencode-desktop.sh --run
    [ "$status" -eq 0 ]
    [[ "$(cat url)" == */latest/download/opencode-desktop-linux-amd64.deb ]]
    [ "$(dpkg-deb -f result.deb Package)" = opencode-desktop ]
    [ "$(dpkg-deb -f result.deb Version)" = 2.7.0-epm1.repacked.1 ]
    [ "$(dpkg-deb -f result.deb Depends)" = libc6 ]
    [ -z "$(dpkg-deb -f result.deb Replaces)" ]
    dpkg-deb -x result.deb result
    [ ! -e result/usr/bin/opencode ]
    [ -x result/usr/bin/opencode-desktop ]
    [ result/opt/OpenCode/ai.opencode -ef result/usr/bin/opencode-desktop ]
    grep -Fx 'Exec=/usr/bin/opencode-desktop %u' result/usr/share/applications/ai.opencode.desktop.desktop
    grep -Fx 'Exec=opencode-desktop %u' result/usr/share/applications/opencode-desktop.desktop
}

@test "Electron Desktop deb keeps its launcher in /opt" {
    make_vendor_deb electron
    run sh recipes/opencode-desktop.sh --run 2.5.1
    [ "$status" -eq 0 ]
    [[ "$(cat url)" == */v2.5.1/opencode-desktop-linux-amd64.deb ]]
    [ "$(dpkg-deb -f result.deb Package)" = opencode-desktop ]
    dpkg-deb -x result.deb result
    [ -x result/opt/OpenCode/ai.opencode ]
    grep -Fx 'Exec=/opt/OpenCode/ai.opencode %U' result/usr/share/applications/opencode-desktop.desktop
}

@test "CLI discovery and updates ignore a manually installed vendor Desktop deb" {
    run sh recipes/opencode.sh --package-name
    [ "$output" = opencode ]
    export VENDOR_DESKTOP=1
    for mode in --installed --installed-version --package-name --remove --run; do
        run sh recipes/opencode.sh "$mode"
        [ "$status" -ne 0 ]
    done
    run sh recipes/opencode.sh --update
    [ "$status" -eq 0 ]
    [ ! -e url ]
    [ ! -e result.deb ]
}

@test "Desktop print-url returns the requested upstream deb without downloading it" {
    run env EPM_OPTIONS=--print-url sh recipes/opencode-desktop.sh --run 2.7.0
    [ "$status" -eq 0 ]
    [[ "$output" == */v2.7.0/opencode-desktop-linux-amd64.deb ]]
    [ ! -e url ]
}

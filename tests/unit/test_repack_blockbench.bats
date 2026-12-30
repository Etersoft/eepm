#!/usr/bin/env bats

@test "Blockbench keeps its RPM name and generic launcher when repacking the lowercase DEB" {
    local recipe="$BATS_TEST_DIRNAME/../../repack.d/blockbench.sh"
    local root="$BATS_TEST_TMPDIR/root"
    local spec="$BATS_TEST_TMPDIR/blockbench.spec"
    mkdir -p "$root"/{usr/bin,opt/Blockbench}
    cd "$root"
    printf 'Name: blockbench\nVersion: 5.2.4\n%%files\n' > "$spec"
    printf '#!/bin/sh\nexit 0\n' > opt/Blockbench/blockbench
    chmod +x opt/Blockbench/blockbench
    run sh "$recipe" "$root" "$spec" blockbench Blockbench_5.2.4.deb
    [ "$status" -eq 0 ]
    grep -Fx 'Name: Blockbench' "$spec"
    [ -x usr/bin/blockbench ]
}

@test "Blockbench honors explicit versions and selects the DEB only on ALT or Debian" {
    cd "$BATS_TEST_TMPDIR"
    mkdir recipes
    ln -s "$BATS_TEST_DIRNAME"/../../play.d/{common,common-outformat,blockbench}.sh recipes/
    export PATH="$PWD:$PATH" EPM_OPTIONS=--print-url SYSTEMARCH=x86_64
    cat > epm <<'EOF'
#!/bin/sh
case "$*" in
    "print info -p") echo "$PKGFORMAT" ;;
    "print info -e") echo "$DISTRO" ;;
    *) exit 1 ;;
esac
EOF
    chmod +x epm
    for pair in ALTLinux/Sisyphus:rpm:deb ALTLinux/p11:rpm:deb Fedora/44:rpm:rpm Debian/13:deb:deb; do
        IFS=: read -r DISTRO PKGFORMAT ext <<< "$pair"
        export DISTRO PKGFORMAT
        run sh recipes/blockbench.sh --run 5.2.4
        [ "$status" -eq 0 ]
        [[ "$output" == */v5.2.4/Blockbench_5.2.4."$ext" ]]
    done
}

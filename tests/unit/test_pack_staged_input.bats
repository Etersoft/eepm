#!/usr/bin/env bats

@test "epm pack can discard a staged input and preserve the original file" {
    local epm="$BATS_TEST_DIRNAME/../../bin/epm"
    local root="$BATS_TEST_TMPDIR"
    [ "$("$epm" print info -g)" = apt-rpm ] || skip "RPM package fixture requires ALT Linux"
    command -v eepm-rpmbuild >/dev/null || command -v rpmbuild >/dev/null || skip "rpmbuild is unavailable"

    mkdir "$root/source" "$root/output" "$root/work"
    printf '%s\n' 'Original archive' > "$root/source/input.zip"
    cat > "$root/recipe.sh" <<'EOF'
#!/bin/sh
set -eu
[ "${EPM_PACK_STAGED_INPUT:-}" = "$1" ]
[ -f "$1" ]
rm -- "$1"

mkdir -p usr/share/doc/epm-staged-input-test
printf '%s\n' 'Packed output' > usr/share/doc/epm-staged-input-test/README
tar -czf epm-staged-input-test-1.0.tar.gz usr
printf '%s\n' 'name: epm-staged-input-test' 'version: 1.0' > epm-staged-input-test-1.0.tar.gz.eepm.yaml
printf '%s\n' "$PWD/epm-staged-input-test-1.0.tar.gz" > "$2"
EOF

    cd "$root/output"
    export BIGTMPDIR="$root/work"
    run "$epm" --non-interactive pack --repack "$root/recipe.sh" "$root/source/input.zip"
    [ "$status" -eq 0 ]
    [ "$(cat "$root/source/input.zip")" = 'Original archive' ]
    [ "$(rpm -qp --qf '%{NAME}' ./epm-staged-input-test-*.rpm)" = epm-staged-input-test ]
}

#!/usr/bin/env bats

setup() {
    cd "$BATS_TEST_TMPDIR"
    ln -s "$BATS_TEST_DIRNAME/../../repack.d/portprotonqt.sh" .
    cat > common-python.sh <<'STUB'
epm() { [ "$*" = "print info -s" ] && echo "$DISTRO"; }
fix_python_path() { :; }
filter_from_python_requires() { :; }
add_python_requires() { :; }
add_directrequires() { printf '%s\n' "$@"; }
add_unirequires() { :; }
STUB
}

@test "PortProtonQt requires both PIL and PIL.ImageQt on Fedora" {
    run env DISTRO=fedora sh ./portprotonqt.sh . test.spec
    [ "$status" -eq 0 ]
    grep -Fxq python3-pillow <<< "$output"
    grep -Fxq python3-pillow-qt <<< "$output"
}

@test "PortProtonQt keeps the Fedora Pillow split specific to Fedora" {
    run env DISTRO=alt sh ./portprotonqt.sh . test.spec
    [ "$status" -eq 0 ]
    [[ "$output" != *python3-pillow-qt* ]]
}

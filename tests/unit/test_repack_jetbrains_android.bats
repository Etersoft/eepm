#!/usr/bin/env bats

check_android_agent() {
    local recipe="$1" source="$2" target="$3" product="$4" subdir="$5"
    local scripts="$BATS_TEST_DIRNAME/../../repack.d"
    local root="$BATS_TEST_TMPDIR/build/root" spec="$BATS_TEST_TMPDIR/build/pkg.spec"
    local agents="$subdir/ICorDebugMobile/agent"
    mkdir -p "$root/$source/bin" "$root/$source/$agents"/{android/x86_64,linux}
    cd "$root"
    printf 'Version: 1.0\n%%files\n' > "$spec"
    touch "$source/bin/$product".{sh,svg,png}
    local android="$agents/android/x86_64/libJetBrains.Debugger.CordbgAgent.so"
    local host="$agents/linux/libhost.so"
    touch "$source/$android" "$source/$host"
    chmod +x "$source/$android"
    run sh "$scripts/$recipe.sh" "$root" "$spec"
    [ "$status" -eq 0 ]
    [ -x "$root/opt/$target/$android" ]
    # generic-post runs separately, so only persisted exclusions apply.
    run sh -c '
        BUILDROOT="$1"
        SPEC="$2"
        . "$3/common.sh"
        epm() { printf "%s\n" "$@"; }
        __get_binary_requires "$BUILDROOT/"
    ' sh "$root" "$spec" "$scripts"
    [ "$status" -eq 0 ]
    [[ "$output" == *"$host"* ]]
    [[ "$output" != *"$android"* ]]
}

@test "CLion keeps the Android debugger but excludes it from host dependencies" {
    check_android_agent CLion clion-1.0 CLion clion plugins/clion-radler/DotFiles
}

@test "Rider keeps the Android debugger but excludes it from host dependencies" {
    check_android_agent Rider "JetBrains Rider-1.0" JetBrains.Rider rider lib/ReSharperHost
}

#!/usr/bin/env bats

@test "Affinity repack configures the AppImage launcher and ignores optional Wine modules" {
    local root="$BATS_TEST_TMPDIR/root"
    local spec="$BATS_TEST_TMPDIR/package.spec"

    mkdir -p "$root/opt/affinity" "$root/usr/bin" "$root/usr/share/applications"
    touch "$root/opt/affinity/AppRun"
    touch "$root/usr/share/applications/affinity.desktop"
    printf '%%files\n/usr/bin/affinity\n/usr/share/applications/affinity.desktop\n' > "$spec"

    run bash "$BATS_TEST_DIRNAME/../../repack.d/affinity.sh" "$root" "$spec"

    [ "$status" -eq 0 ]
    grep -Fx 'export APPDIR="/opt/affinity"' "$root/usr/bin/affinity"
    grep -Fx 'export APPIMAGE="/usr/bin/affinity"' "$root/usr/bin/affinity"
    grep -Fx 'exec "/opt/affinity/AppRun" "$@"' "$root/usr/bin/affinity"
    [ -f "$root/usr/share/applications/Affinity.desktop" ]
    [ ! -e "$root/usr/share/applications/affinity.desktop" ]
    grep -Fx '/usr/share/applications/Affinity.desktop' "$spec"
    ! grep -Fx '/usr/share/applications/affinity.desktop' "$spec"
    grep -Fx 'libpcap.so.1()(64bit)' "$root/.eepm_ignore_lib_requires"
    grep -Fx 'libavcodec.so.63()(64bit)' "$root/.eepm_ignore_lib_requires"
    grep -Fx 'libavformat.so.63()(64bit)' "$root/.eepm_ignore_lib_requires"
    grep -Fx 'libavutil.so.61()(64bit)' "$root/.eepm_ignore_lib_requires"
}

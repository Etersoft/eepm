#!/usr/bin/env bats

@test "Packet Tracer cleanup can remove nested examples without changing files or following links" {
    local recipe="$BATS_TEST_DIRNAME/../../repack.d/PacketTracer.sh"
    local root="$BATS_TEST_TMPDIR/root"
    local spec="$BATS_TEST_TMPDIR/pkg.spec"
    mkdir -p "$root"
    cd "$root"
    mkdir -p opt/pt/{bin/qtwebengine_locales,saves,templates/"Custom Devices",translations} usr/share/applications
    printf '%%files\n' > "$spec"
    printf '#!/bin/sh\nexit 0\n' > opt/pt/packettracer
    echo 'Exec=/opt/pt/packettracer' > usr/share/applications/pt.desktop
    touch opt/pt/bin/{icudtl.dat,qtwebengine_devtools_resources.pak,qtwebengine_resources{,_100p,_200p}.pak}
    touch opt/pt/saves/example.pkt "opt/pt/templates/Custom Devices/meter.ptd"
    mkdir "$BATS_TEST_TMPDIR/external"
    ln -s "$BATS_TEST_TMPDIR/external" opt/pt/templates/link
    chmod 0444 opt/pt/saves/example.pkt
    chmod 0555 "$BATS_TEST_TMPDIR/external" opt/pt/saves opt/pt/templates "opt/pt/templates/Custom Devices"
    run sh "$recipe" "$root" "$spec"
    [ "$status" -eq 0 ]
    [ "$(stat -c %a opt/pt/saves/example.pkt)" = 444 ]
    [ "$(stat -c %a "$BATS_TEST_TMPDIR/external")" = 555 ]
    for dir in opt/pt/saves opt/pt/templates "opt/pt/templates/Custom Devices"; do
        [ "$(stat -c %a "$dir")" = 755 ]
    done
    rm -r -f opt/pt
}

teardown() {
    chmod -R u+w "$BATS_TEST_TMPDIR"
}

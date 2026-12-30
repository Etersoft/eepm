#!/usr/bin/env bats

setup() {
    cd "$BATS_TEST_TMPDIR"
    mkdir recipes
    ln -s "$BATS_TEST_DIRNAME"/../../play.d/{common,common-outformat,portprotonqt}.sh recipes/
    export PATH="$PWD:$PATH" SYSTEMARCH=x86_64 EPM_OPTIONS=--print-url EPMVERSION=3.64.77
    export BASE=https://git.linux-gaming.ru/Linux-Gaming/PortProtonQt/releases/download
    export PKGFORMAT=rpm
    cat > epm <<'STUB'
#!/bin/sh
case "$*" in
    "tool eget -q -O- "*/app-versions/portprotonqt) echo "1.5.0 1.fc43" ;;
    "tool eget --check-url "*) exit 0 ;;
    "--quiet tool eget -q -O- "*/releases/latest) echo '{}' ;;
    "--inscript --quiet tool json -b")
        for release in 1.fc44 1.fc43; do
            printf '["assets",0,"browser_download_url"] "%s/v1.5.0/portprotonqt-1.5.0-%s.x86_64.rpm"\n' "$BASE" "$release"
        done ;;
    *) exit 1 ;;
esac
STUB
    chmod +x epm
}

@test "PortProtonQt keeps the catalog RPM dist tag exactly once" {
    run sh recipes/portprotonqt.sh --run
    [ "$status" -eq 0 ]
    [ "${lines[-1]}" = "$BASE/v1.5.0/portprotonqt-1.5.0-1.fc43.x86_64.rpm" ]
}

@test "PortProtonQt uses fc43 by default and respects an explicit Fedora build" {
    run sh recipes/portprotonqt.sh --run 1.4.0 1
    [ "${lines[-1]}" = "$BASE/v1.4.0/portprotonqt-1.4.0-1.fc43.x86_64.rpm" ]
    run sh recipes/portprotonqt.sh --run 1.5.0 1.fc44
    [ "${lines[-1]}" = "$BASE/v1.5.0/portprotonqt-1.5.0-1.fc44.x86_64.rpm" ]
    run env EPM_OPTIONS="--latest --print-url" sh recipes/portprotonqt.sh --run
    [ "${lines[-1]}" = "$BASE/v1.5.0/portprotonqt-1.5.0-1.fc43.x86_64.rpm" ]
}

@test "PortProtonQt ignores RPM release data when selecting the DEB" {
    run env PKGFORMAT=deb sh recipes/portprotonqt.sh --run
    [ "$status" -eq 0 ]
    [ "${lines[-1]}" = "$BASE/v1.5.0/portprotonqt_1.5.0_amd64.deb" ]
}

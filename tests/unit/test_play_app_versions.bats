#!/usr/bin/env bats

setup() {
    local repo="$BATS_TEST_DIRNAME/../.."
    cd "$BATS_TEST_TMPDIR"
    ln -s "$repo/play.d/"{common,common-outformat}.sh .
    export PATH="$PWD:$PATH" SYSTEMARCH=x86_64 EPM_OPTIONS=--print-url EPMVERSION=3.64.76
    export CATALOG='3.3.3+7 1'
    cat >epm <<'STUB'
#!/bin/sh
case "$*" in
    "tool eget -q -O- "*/app-versions/demo)
        [ "$CATALOG" != missing ] || exit 1
        echo "$CATALOG" ;;
    "installed demo"|"status --repacked demo") exit 0 ;;
    "print version for package demo") echo 3.3.2 ;;
    "print release for package demo") echo epm1.repacked.1 ;;
    "print compare package version 3.3.3+7-1 3.3.2-1") echo 1 ;;
    *) exit 1 ;;
esac
STUB
    chmod +x epm
    cat >demo.sh <<'SCRIPT'
#!/bin/sh
PKGNAME=demo
VERSION="$2"
RELEASE="$3"
. ./common.sh
echo "$VERSION $RELEASE"
SCRIPT
}

@test "play does not append the default RPM release to a catalog version with a numeric build" {
    run sh ./demo.sh --run
    [ "$status" -eq 0 ]
    [ "${lines[-1]}" = '3.3.3+7 *' ]
}

@test "play keeps the RPM release for version comparison before selecting the download" {
    run sh ./demo.sh --available-version
    [ "${lines[-1]}" = '3.3.3+7-1' ]
    run env EPM_OPTIONS= sh ./demo.sh --update
    [ "$status" -eq 0 ]
    [ "${lines[-1]}" = '3.3.3+7 *' ]
}

@test "play preserves explicit releases and unrelated catalog versions" {
    run sh ./demo.sh --run 3.3.3+7 1
    [ "${lines[-1]}" = '3.3.3+7 1' ]
    for entry in '3.3.3 1' '3.3.3+7 2' '1.0+git123 1' '1.0+7beta 1'; do
        run env CATALOG="$entry" sh ./demo.sh --run
        [ "${lines[-1]}" = "$entry" ]
    done
}

@test "play searches all releases when the catalog entry is missing or empty" {
    for entry in missing ''; do
        run env CATALOG="$entry" sh ./demo.sh --run
        [ "$status" -eq 0 ]
        [ "${lines[-1]}" = '* *' ]
    done
}

@test "play still defaults to release 1 for a version-only catalog entry" {
    run env CATALOG=3.3.3 sh ./demo.sh --run
    [ "$status" -eq 0 ]
    [ "${lines[-1]}" = '3.3.3 1' ]
}

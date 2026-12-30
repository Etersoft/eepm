#!/usr/bin/env bats

setup() {
    cd "$BATS_TEST_TMPDIR"
    mkdir recipes
    ln -s "$BATS_TEST_DIRNAME"/../../play.d/{common,common-outformat,wps-office-dicts}.sh recipes/
    export PATH="$PWD:$PATH" SYSTEMARCH=x86_64 EPM_OPTIONS="" EPMVERSION=3.64.77
    cat > epm <<'STUB'
#!/bin/sh
case "$*" in
    "status --installed wps-office") test -f installed ;;
    "play wps-office") echo wps >> calls; exit "${WPS_STATUS:-0}" ;;
    "pack "*) echo dicts >> calls ;;
    *) exit 1 ;;
esac
STUB
    chmod +x epm
}

@test "WPS dictionaries install the missing office suite first and leave existing installations alone" {
    run sh recipes/wps-office-dicts.sh --run 24.8.7.1
    [ "$status" -eq 0 ]
    [ "$(cat calls)" = $'wps\ndicts' ]
    touch installed
    : >calls
    run sh recipes/wps-office-dicts.sh --run 24.8.7.1
    [ "$status" -eq 0 ]
    [ "$(cat calls)" = dicts ]
}

@test "WPS dictionary installation stops if the base package fails" {
    run env WPS_STATUS=1 sh recipes/wps-office-dicts.sh --run 24.8.7.1
    [ "$status" -ne 0 ]
    [ "$(cat calls)" = wps ]
}

@test "WPS dictionaries do not install the suite during URL lookup, downloads or simulation" {
    run env EPM_OPTIONS=--print-url sh recipes/wps-office-dicts.sh --run 24.8.7.1
    [ "$status" -eq 0 ]
    [[ "${lines[-1]}" == */tags/24.8.7.1.zip ]]
    [ ! -e calls ]
    for option in --download-only --save-only --dry-run --nodeps; do
        : >calls
        run env EPM_OPTIONS="$option" sh recipes/wps-office-dicts.sh --run 24.8.7.1
        [ "$status" -eq 0 ]
        [ "$(cat calls)" = dicts ]
    done
}

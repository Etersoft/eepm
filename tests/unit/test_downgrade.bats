#!/usr/bin/env bats

setup() {
    local EPM_DIR="$BATS_TEST_DIRNAME/../.."
    load_helper() { :; }
    source "$EPM_DIR/bin/epm-downgrade"

    BASEDISTRNAME=alt
    PMTYPE=apt-rpm
    non_interactive=--auto
    preferences="$BATS_TEST_TMPDIR/preferences"
    upgrade_status=0
    info() { :; }
    update_repo_if_needed() { :; }
    __epm_add_alt_apt_downgrade_preferences() { touch "$preferences"; }
    epm_upgrade() {
        [ -f "$preferences" ] || return 1
        return "$upgrade_status"
    }
    sudocmd() {
        [ "$*" = "rm -f /etc/apt/preferences" ] || return 1
        rm "$preferences"
    }
}

@test "automatic downgrade returns the package transaction error after removing apt preferences" {
    upgrade_status=100
    run epm_downgrade

    [ "$status" -eq 100 ]
    [ ! -e "$preferences" ]
}

@test "successful downgrade removes apt preferences and returns success" {
    run epm_downgrade

    [ "$status" -eq 0 ]
    [ ! -e "$preferences" ]
}

#!/usr/bin/env bats

setup() {
    local EPM_DIR="$BATS_TEST_DIRNAME/../.."
    load_helper() { :; }
    source "$EPM_DIR/bin/epm-sh-altlinux"
    source "$EPM_DIR/bin/epm-repo"
    source "$EPM_DIR/bin/epm-addrepo"

    BASEDISTRNAME=alt
    PMTYPE=apt-rpm
    DISTRARCH=x86_64
    DISTRVERSION=Sisyphus
    quiet=1
    sources="$BATS_TEST_TMPDIR/sources.list"
    confirm_info() { :; }
    __get_current_mirror() { :; }
    __alt_dnf_uses_aptrpm_repos() { return 1; }
    try_change_alt_repo() { :; }
    end_change_alt_repo() { :; }
    is_url() { return 1; }
    is_taskarg() { return 1; }
    __get_sign() { echo '[alt]'; }
    sudocmd() { return 1; }
    epm() {
        case "$1 $2" in
            'repo rm') : > "$sources" ;;
            'repo add') printf '%s\n' "$3" >> "$sources" ;;
            'addrepo '*) shift; __epm_addrepo_altlinux "$@" ;;
            *) return 1 ;;
        esac
    }
}

@test "repo set accepts Deferred and deferred on apt-rpm" {
    for branch in Deferred deferred; do
        run epm_repo set "$branch"

        [ "$status" -eq 0 ]
        [ "$(wc -l < "$sources")" -eq 3 ]
        for arch in noarch x86_64 x86_64-i586; do
            grep -Fxq "rpm [alt] https://download.etersoft.ru/pub Etersoft/Sisyphus/Deferred/$arch classic" "$sources"
        done
    done
}

@test "repo set accepts new and legacy Deferred channels on apt-rpm" {
    for pair in testing:BETA beta:BETA unstable:DEVEL devel:DEVEL; do
        run epm_repo set "deferred-${pair%:*}"
        [ "$status" -eq 0 ]
        [ "$(grep -Fc " Etersoft/Sisyphus/Deferred_${pair#*:}/" "$sources")" -eq 3 ]
    done
}

@test "repo management selects only the requested Deferred channel" {
    __alt_dnf_uses_apt_sources() { return 1; }
    epm_repoenable() { echo "$*"; }
    epm_repodisable() { echo "$*"; }
    epm_removerepo() { echo "$*"; }
    for cmd in enable disable rm; do
        PMTYPE=apt-rpm
        [ "$(epm_repo "$cmd" deferred)" = Etersoft/Sisyphus/Deferred/ ]
        [ "$(epm_repo "$cmd" deferred-testing)" = Etersoft/Sisyphus/Deferred_BETA/ ]
        PMTYPE=dnf5-rpm
        [ "$(epm_repo "$cmd" deferred-unstable)" = deferred-devel ]
    done
}

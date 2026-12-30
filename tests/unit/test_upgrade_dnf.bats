#!/usr/bin/env bats

load helpers

setup() {
    load_epm_sh_functions
    load_helper() { :; }
    source "$EPM_DIR/bin/epm-upgrade"
    BASEDISTRNAME=alt
    PMTYPE=dnf5-rpm
    DNFCMD=dnf5
    update_repo_if_needed() { :; }
    warmup_bases() { :; }
    is_taskarg() { return 1; }
    __epm_check_container_issue_43533() { :; }
    __check_upgrade_conditions() { :; }
    __alt_dnf_installonly_opt() { echo --setopt=installonlypkgs=kernel; }
    inputisatty() { return 0; }
    isatty() { return 0; }
    info() { :; }
    warning() { echo "$*"; }
    sudocmd() { echo "$*"; return "${result:-0}"; }
}

@test "dnf5 interactive upgrade can replace obsolete packages after confirmation" {
    run epm_upgrade
    [ "$status" -eq 0 ]
    [ "$output" = "dnf5 --setopt=installonlypkgs=kernel upgrade --allowerasing" ]
}

@test "dnf5 auto upgrade requires explicit permission for removals" {
    non_interactive=--auto
    run epm_upgrade
    [ "$output" = "dnf5 -y --setopt=installonlypkgs=kernel upgrade" ]
    allow_remove=--allow-remove
    run epm_upgrade
    [ "$output" = "dnf5 -y --setopt=installonlypkgs=kernel upgrade --allowerasing" ]
}

@test "dnf5 no-remove and redirected input or output keep erasing disabled" {
    noremove=--no-remove run epm_upgrade
    [ "$output" = "dnf5 --setopt=installonlypkgs=kernel upgrade" ]
    inputisatty() { return 1; }
    run epm_upgrade
    [ "$output" = "dnf5 --setopt=installonlypkgs=kernel upgrade" ]
    inputisatty() { return 0; }
    isatty() { return 1; }
    run epm_upgrade
    [ "$output" = "dnf5 --setopt=installonlypkgs=kernel upgrade" ]
}

@test "dnf5 upgrade failure preserves exit status and suggests a preview" {
    non_interactive=--auto
    result=42
    run epm_upgrade
    [ "$status" -eq 42 ]
    [[ "$output" == *"--allow-remove"*"--simulate"* ]]
}

@test "dnf5 preview shows removals without accepting a transaction" {
    dryrun=--dry-run
    non_interactive=--auto
    allow_remove=--allow-remove
    run epm_upgrade
    [ "$output" = "dnf5 --assumeno --setopt=installonlypkgs=kernel upgrade --allowerasing" ]
}

@test "dnf5 download-only resolves the same packages as upgrade" {
    download_only=--download-only
    run epm_upgrade
    [ "$output" = "dnf5 upgrade --downloadonly --allowerasing" ]
}

@test "dnf4 interactive upgrade keeps its default policy" {
    PMTYPE=dnf-rpm
    DNFCMD=dnf
    run epm_upgrade
    [ "$output" = "dnf --setopt=installonlypkgs=kernel upgrade" ]
}

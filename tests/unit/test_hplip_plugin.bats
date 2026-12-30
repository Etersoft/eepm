#!/usr/bin/env bats

load helpers

setup() {
    eval "$(sed -n '/^get_target_version()/,/^}/p' "$EPM_DIR/play.d/hplip-plugin.sh")"
    eval "$(sed -n '/^check_for_product_update()/,/^}/p' "$EPM_DIR/play.d/common.sh")"
    PKGNAME=hplip-plugin
    DRIVER_VERSION=3.26.4
    PLUGIN_VERSION=3.25.8
    DRIVER_INSTALLED=1
    VERSION=''
    latest=''
    force=''

    __lowpkgname() { echo "$1"; }
    get_installed_full_version() { echo "$PLUGIN_VERSION-epm1.repacked.1"; }
    load_latest_version() { echo 'Unexpected app-versions lookup' >&2; exit 90; }
    epm() {
        case "$*" in
            'status --installed hplip') [ "$DRIVER_INSTALLED" = 1 ] ;;
            'print version for package hplip') echo "$DRIVER_VERSION" ;;
            'print version for package hplip-plugin') echo "$PLUGIN_VERSION" ;;
            'tool estrlist has_space hplip-plugin') return 1 ;;
            *) return 91 ;;
        esac
    }
}

@test "HPLIP upgrade selects its matching plugin without consulting the catalog" {
    check_target() { check_for_product_update --update; echo "target=$VERSION"; }
    run check_target
    [ "$status" -eq 0 ]
    [[ "$output" == *'target=3.26.4'* ]]
}

@test "matching HPLIP plugin is not reinstalled" {
    PLUGIN_VERSION=3.26.4
    check_target() { check_for_product_update --update; echo unexpected-install; }
    run check_target
    [ "$status" -eq 0 ]
    [[ "$output" == *'already matches the target version 3.26.4'* ]]
    [[ "$output" != *unexpected-install* ]]
}

@test "older installed HPLIP selects its own plugin version" {
    DRIVER_VERSION=3.25.8
    PLUGIN_VERSION=3.26.4
    check_target() { check_for_product_update --run; echo "target=$VERSION"; }
    run check_target
    [ "$status" -eq 0 ]
    [[ "$output" == *'target=3.25.8'* ]]
}

@test "target version requires an installed HPLIP" {
    DRIVER_INSTALLED=0
    run get_target_version
    [ "$status" -eq 1 ]
    [ -z "$output" ]
}

setup_bulk() {
    eval "$(sed -n '/^__list_available_updates()/,/^}/p' "$EPM_DIR/bin/epm-play")"
    psdir="$EPM_DIR/play.d"
    TMPDIR="$BATS_TEST_TMPDIR"
    export TMPDIR
    short=1
    quiet=''
    PKGFORMAT=rpm
    CATALOG='hplip-plugin 3.26.4 1'
    remove_on_exit() { :; }
    __get_installed_table_with_versions() { echo "hplip-plugin hplip-plugin $PLUGIN_VERSION"; }
    __download_versions_list() { echo "$CATALOG" > "$1"; }
    __run_script() {
        [ "$1 $2" = 'hplip-plugin --available-version' ] || return 92
        get_target_version
    }
    __compare_versions() { echo 'Unexpected catalog comparison' >&2; return 93; }
}

@test "bulk update does not repeatedly offer a matching plugin when catalog is newer" {
    setup_bulk
    DRIVER_VERSION=3.25.8
    PLUGIN_VERSION=3.25.8
    run __list_available_updates
    [ "$status" -eq 0 ]
    [ -z "$output" ]
    run __list_available_updates
    [ "$status" -eq 0 ]
    [ -z "$output" ]
}

@test "bulk update finds a driver upgrade even when catalog still lists old plugin" {
    setup_bulk
    CATALOG='hplip-plugin 3.25.8 1'
    run __list_available_updates
    [ "$status" -eq 0 ]
    [ "$output" = hplip-plugin ]
}

@test "bulk update finds target-bound apps missing from catalog" {
    setup_bulk
    CATALOG='unrelated 1.0 1'
    run __list_available_updates
    [ "$status" -eq 0 ]
    [ "$output" = hplip-plugin ]
}

@test "bulk update also corrects a plugin newer than its installed driver" {
    setup_bulk
    DRIVER_VERSION=3.25.8
    PLUGIN_VERSION=3.26.4
    run __list_available_updates
    [ "$status" -eq 0 ]
    [ "$output" = hplip-plugin ]
}

@test "bulk update does not use catalog when the target driver is absent" {
    setup_bulk
    DRIVER_INSTALLED=0
    run __list_available_updates
    [ "$status" -eq 0 ]
    [ -z "$output" ]
}

prepare_plugin_recipe() {
    cd "$BATS_TEST_TMPDIR"
    mkdir recipes
    ln -s "$EPM_DIR"/play.d/{common,common-outformat,hplip-plugin}.sh recipes/
    export PATH="$PWD:$PATH" SYSTEMARCH=x86_64 EPM_OPTIONS="" EPMVERSION=3.64.77
    cat > epm <<'STUB'
#!/bin/sh
case "$*" in
    "status --installed hplip") test -f installed ;;
    "installed hplip-plugin") exit 0 ;;
    "install hplip") echo driver >>calls; test -z "$FAIL_DRIVER" && touch installed ;;
    "print version for package hplip") test -f installed && echo 3.25.1 ;;
    "print compare 3.25.1 3.25.2") echo -1 ;;
    "tool eget --check-url "*) exit 0 ;;
    "pack "*) echo "$*" >>calls ;;
    *) exit 1 ;;
esac
STUB
    chmod +x epm
}

@test "explicit plugin install installs the missing driver and reads its actual version" {
    prepare_plugin_recipe
    run sh recipes/hplip-plugin.sh --run
    [ "$status" -eq 0 ]
    [ "$(head -1 calls)" = driver ]
    [[ "$(tail -1 calls)" == "pack "*"/hplip-3.25.1-plugin.run" ]]
    : >calls
    run sh recipes/hplip-plugin.sh --run
    [ "$status" -eq 0 ]
    [ "$(wc -l <calls)" -eq 1 ]
    [[ "$(cat calls)" == "pack "*"/hplip-3.25.1-plugin.run" ]]
}

@test "missing HPLIP does not trigger installation during a query, simulation or download" {
    prepare_plugin_recipe
    for option in --print-url --save-only --download-only --nodeps --dry-run; do
        run env EPM_OPTIONS="$option" sh recipes/hplip-plugin.sh --run
        [ "$status" -ne 0 ]
    done
    run sh recipes/hplip-plugin.sh --available-version
    [ "$status" -ne 0 ]
    [ ! -e calls ]
}

@test "plugin installation stops if the driver fails" {
    prepare_plugin_recipe
    run env FAIL_DRIVER=1 sh recipes/hplip-plugin.sh --run
    [ "$status" -ne 0 ]
    [ "$(cat calls)" = driver ]
}

@test "plugin update never reinstalls a removed driver" {
    prepare_plugin_recipe
    run env EPM_OPTIONS=--latest sh recipes/hplip-plugin.sh --update
    [ "$status" -ne 0 ]
    [[ "$output" == *"hplip package is not installed"* ]]
    [ ! -e calls ]
}

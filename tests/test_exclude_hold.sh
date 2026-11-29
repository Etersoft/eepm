#!/bin/bash

set -eu
source_dir="$(cd "$(dirname "$0")/.." && pwd)"
work="$(mktemp -d "${TMPDIR:-/tmp}/exclude-hold.XXXXXX")"
trap 'rm -rf -- "$work"' EXIT

load_helper() { :; }
info() { echo "$*" >&2; }
warning() { echo "$*" >&2; }
strip_spaces() { echo "$*" | xargs; }
. "$source_dir/bin/epm-mark"
. "$source_dir/bin/epm-upgrade"
. "$source_dir/bin/epm-downgrade"
__epm_upgrade_do() { echo transaction >> "$work/calls"; return "${transaction_rc:-0}"; }
__epm_downgrade_do() { __epm_upgrade_do; }
epm_mark_checkhold() { [ "$1" = existing ]; }
epm_mark_hold()
{
    echo "hold $1" >> "$work/calls"
    [ "$1" != broken ]
}
epm_mark_unhold() { echo "unhold $1" >> "$work/calls"; }

check_calls()
{
    test "$(cat "$work/expected")" = "$(cat "$work/calls")" || {
        echo 'Unexpected hold/transaction calls:' >&2
        cat "$work/calls" >&2
        return 1
    }
}

for command in epm_upgrade epm_downgrade; do
    for scenario in first-failure partial-failure success transaction-failure; do
        (
            : > "$work/calls"
            trap 'echo previous >> "$work/calls"' EXIT
            transaction_rc=0
            case "$scenario" in
                first-failure) exclude="existing broken later"; expected=1 ;;
                partial-failure) exclude="existing good broken later"; expected=1 ;;
                success) exclude="existing good later"; expected=0 ;;
                transaction-failure) exclude="existing good later"; transaction_rc=7; expected=7 ;;
            esac
            rc=0
            "$command" || rc=$?
            test "$rc" = "$expected"
            case "$scenario" in
                first-failure) printf 'hold broken\n' > "$work/expected" ;;
                partial-failure) printf 'hold good\nhold broken\nunhold good\n' > "$work/expected" ;;
                *) printf 'hold good\nhold later\ntransaction\nunhold good\nunhold later\n' > "$work/expected" ;;
            esac
            check_calls
        )
        echo previous >> "$work/expected"
        check_calls
        echo "PASS $command $scenario"
    done
done

# Exercise the real ALT hold loop: an earlier failure must not be hidden.
(
    . "$source_dir/bin/epm-mark"
    __alt_test_glob() { :; }
    is_wildcard() { case "$1" in *\*) return 0;; *) return 1;; esac; }
    resolve_installed_packages() { echo 'broken good'; }
    epm() { echo 'broken good'; }
    __alt_mark_hold_package() { [ "$1" != broken ]; }
    for package in named 'glob*'; do
        rc=0
        __alt_mark_hold "$package" || rc=$?
        test "$rc" != 0
    done
)
echo 'PASS ALT hold failure propagation'

# Use the real APT-RPM hold implementation with a failed privileged write.
(
    . "$source_dir/bin/epm-mark"
    BASEDISTRNAME=alt
    PMTYPE=apt-rpm
    __alt_test_glob() { :; }
    is_wildcard() { return 1; }
    resolve_installed_packages() { echo "$*"; }
    showcmd() { :; }
    sudorun()
    {
        echo "$*" >> "$work/calls"
        echo 'tee: hold file: Read-only file system' >&2
        return 1
    }
    for command in epm_upgrade epm_downgrade; do
        : > "$work/calls"
        exclude=broken
        rc=0
        "$command" || rc=$?
        test "$rc" != 0
        test "$(cat "$work/calls")" = 'tee /etc/apt/apt.conf.d/hold-broken.conf'
        test -z "$__epm_exclude_holdlist"
        echo "PASS $command APT-RPM write failure"
    done
)

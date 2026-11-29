#!/bin/bash

set -e
source_dir="$(cd "$(dirname "$0")/.." && pwd)"
work="$(mktemp -d "${TMPDIR:-/tmp}/task-preview.XXXXXX")"
trap 'rm -rf -- "$work"' EXIT

load_helper()
{
    case "$1" in
        epm-install-print-command)
            . "$source_dir/bin/$1" ;;
    esac
}
. "$source_dir/bin/epm-sh-altlinux"
. "$source_dir/bin/epm-install-alt"
. "$source_dir/bin/epm-install"
. "$source_dir/bin/epm-sh-backend"
. "$source_dir/bin/epm-repopkg"

show_command_only=1
BASEDISTRNAME=alt
DISTRARCH=x86_64
DNFCMD=dnf
non_interactive=--auto
BIGTMPDIR="$work"
__epm_update() { echo apt-update >> "$work/actions"; }
__use_tmp_dnf_for_tasks() { __EPM_DNF_REPO_OPTIONS="--repofrompath=task,https://example.test/$1"; }
get_task_status() { return 0; }
remove_on_exit() { :; }
docmd() { echo command >> "$work/actions"; }
epm_install_files() { echo rpm-install >> "$work/actions"; }
epm_install_names() { echo names-install >> "$work/actions"; }
epm() { echo example; }
estrlist() { bash "$source_dir/bin/tools_estrlist" "$@"; }
isnumber() { [[ "$1" =~ ^[0-9]+$ ]]; }
info() { echo "$*" >&2; }
warning() { echo "$*" >&2; }
fatal() { echo "$*" >&2; exit 1; }
confirm_info() { echo prompt >> "$work/actions"; }
__generate_task_sourceslist() { echo "rpm https://example.test/$1 x86_64 task"; }
__get_system_sourceslist() { echo 'rpm https://system.test p11 classic'; }
get_task_packages() { printf '%s\n' example example-devel other; }
fetch_url()
{
    printf 'example\t1-alt1\tx86_64\texample-1-alt1.x86_64.rpm\t100/x86_64/example-1-alt1.x86_64.rpm\n'
    printf 'other\t1-alt1\tnoarch\tother-1-alt1.noarch.rpm\t100/noarch/other-1-alt1.noarch.rpm\n'
    printf 'foreign\t1-alt1\taarch64\tforeign.rpm\t100/aarch64/foreign.rpm\n'
}
__alt_dnf_supports_aptrpm() { [ "$supports_aptrpm" = yes ]; }

for backend in apt-rpm dnf-rpm dnf5-rpm; do
    for supports_aptrpm in yes no; do
        PMTYPE="$backend"
        for request in 123456/example task/123456/example 123456 url; do
            : > "$work/actions"
            pkg_names="$request"
            pkg_urls=''
            if [ "$request" = url ]; then
                pkg_names=''
                pkg_urls=https://git.altlinux.org/tasks/123456
            fi
            interactive=1
            epm_install > "$work/out"
            test ! -s "$work/actions"
            bash -n "$work/out"
            # Execute the emitted script with harmless package-manager stand-ins.
            (
                export TMPDIR="$work"
                apt-get()
                {
                    while [ "$#" -gt 0 ] && [ "$1" != -c ]; do shift; done
                    test "$1" = -c
                    test -f "$2"
                    grep -Fq 'Dir::State::lists' "$2"
                    echo apt >> "$work/emitted-actions"
                }
                eget()
                {
                    test "$1" = -O
                    touch "$2"
                    echo download >> "$work/emitted-actions"
                }
                epm()
                {
                    [ "$1" != --auto ] || shift
                    test "$1" = install
                    shift
                    for file in "$@"; do test -f "$file"; done
                    echo file-install >> "$work/emitted-actions"
                }
                dnf() { echo dnf >> "$work/emitted-actions"; }
                . "$work/out"
            )
            test -s "$work/emitted-actions"
            rm "$work/emitted-actions"
            case "$backend:$supports_aptrpm" in
                apt-rpm:*)
                    grep -Fq "apt-get -c $work/eepm/apt-cache/apt.conf update" "$work/out"
                    grep -Fq 'rpm https://example.test/123456 x86_64 task' "$work/eepm/apt-cache/sources.list"
                    grep -Fq 'install example' "$work/out"
                    ;;
                *:yes)
                    grep -Fq 'dnf install' "$work/out"
                    grep -Fq -- '--repofrompath=task,https://example.test/123456' "$work/out"
                    ;;
                *:no)
                    grep -Fq 'eget -O' "$work/out"
                    grep -Fq 'epm --auto install' "$work/out"
                    grep -Fq 'example-1-alt1.x86_64.rpm' "$work/out"
                    ! grep -Fq foreign.rpm "$work/out"
                    case "$request" in
                        */example) ! grep -Fq other-1-alt1.noarch.rpm "$work/out" ;;
                        *) grep -Fq other-1-alt1.noarch.rpm "$work/out" ;;
                    esac
                    ;;
            esac
            echo "PASS $backend aptrpm=$supports_aptrpm $request"
        done
    done
done

# Failed metadata lookup must not print an install command.
(
    __generate_task_sourceslist() { return 1; }
    fetch_url() { return 1; }
    supports_aptrpm=no
    for PMTYPE in apt-rpm dnf-rpm dnf5-rpm; do
        : > "$work/actions"
        rc=0
        __epm_install_alt_task_list example 123456 > "$work/out" || rc=$?
        test "$rc" != 0
        ! grep -q ' install ' "$work/out"
        test ! -s "$work/actions"
        echo "PASS $PMTYPE metadata failure"
    done
)

# Retain the mutating path without --show-command-only.
show_command_only=''
PMTYPE=apt-rpm
epm_install() { echo normal-install >> "$work/actions"; }
: > "$work/actions"
__epm_install_alt_task_list example 123456
test "$(cat "$work/actions")" = 'apt-update
normal-install'
echo 'PASS regular task installation unchanged'

# The shared task parser must still download native and noarch RPMs normally.
: > "$work/actions"
docmd() { printf '%s\n' "$*" >> "$work/actions"; }
__download_task_rpms "$work/rpms" 123456
test "$(wc -l < "$work/actions")" = 2
grep -Fq example-1-alt1.x86_64.rpm "$work/actions"
grep -Fq other-1-alt1.noarch.rpm "$work/actions"
! grep -q foreign.rpm "$work/actions"
echo 'PASS regular task downloads unchanged'

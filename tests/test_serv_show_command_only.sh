#!/bin/bash

set -eu

serv="$(dirname "$(realpath "$0")")/../bin/serv"
work=$(mktemp -d "${TMPDIR:-/tmp}/serv-preview.XXXXXX")
trap 'rm -r -- "$work"' EXIT
mkdir "$work/bin" "$work/init.d"

export SERV_TEST_CALLS="$work/calls" SERV_TEST_ID="$(command -v id)"
export SERV_TEST_UID=1000 SERV_TEST_ACTIVE=1
export SERV_TEST_FRAGMENT=/etc/systemd/system/example.service
export PATH="$work/bin:$PATH" INITDIR="$work/init.d" SERV_BACKEND=systemd
unset EPMNOSUDO FORCESERVICE

cat >"$work/mock" <<'EOF'
#!/bin/sh
case "${0##*/}:$*" in
    'id:-u') echo "$SERV_TEST_UID"; exit 0 ;;
    id:*) exec "$SERV_TEST_ID" "$@" ;;
esac
printf '%s %s\n' "${0##*/}" "$*" >>"$SERV_TEST_CALLS"
case "${0##*/}:$*" in
    'systemctl:show -p FragmentPath example.service'|'systemctl:--user show -p FragmentPath example.service')
        printf 'FragmentPath=%s\n' "$SERV_TEST_FRAGMENT" ;;
    'systemctl:is-active --quiet example.service'|'systemctl:--user is-active --quiet example.service')
        [ "$SERV_TEST_ACTIVE" = 1 ] || exit 3 ;;
    *) exit 99 ;;
esac
EOF
chmod +x "$work/mock"
for name in id sudo systemctl; do
    ln -s "$work/mock" "$work/bin/$name"
done
ln -s "$work/mock" "$INITDIR/example"

run()
{
    : >"$SERV_TEST_CALLS"
    bash "$serv" "$@" >"$work/out" 2>"$work/err"
}

shows()
{
    grep -Fxq -- " \$ $*" "$work/err" || { cat "$work/err" >&2; return 1; }
}

run --show-command-only start example.service
shows sudo systemctl start example.service
test ! -s "$SERV_TEST_CALLS"

SERV_TEST_UID=0 run --show-command-only start example.service
grep -Fxq ' # systemctl start example.service' "$work/err"
test ! -s "$SERV_TEST_CALLS"

run --show-command-only --quiet start example.service
test ! -s "$work/out"
test ! -s "$work/err"
test ! -s "$SERV_TEST_CALLS"

run --show-command-only --short list-all
shows systemctl list-unit-files --type=service
test ! -s "$work/out"
test ! -s "$SERV_TEST_CALLS"

run --show-command-only --short list
shows systemctl list-units --type=service
test "$(wc -l <"$work/err")" -eq 1
test ! -s "$work/out"
test ! -s "$SERV_TEST_CALLS"

run --show-command-only is-active example.service
shows systemctl is-active --quiet example.service
test ! -s "$SERV_TEST_CALLS"

SERV_BACKEND=service-initd run --show-command-only is-active example
shows sudo "$INITDIR/example" status
test ! -s "$SERV_TEST_CALLS"

run --show-command-only edit example.service
shows sudo --preserve-env=SYSTEMD_EDITOR,EDITOR,VISUAL systemctl edit --full example.service
shows sudo systemctl restart example.service
test "$(cat "$SERV_TEST_CALLS")" = 'systemctl show -p FragmentPath example.service
systemctl is-active --quiet example.service'

SERV_TEST_ACTIVE=0 SERV_TEST_FRAGMENT=/usr/lib/systemd/system/example.service \
    run --show-command-only --user edit example.service
shows systemctl --user edit example.service
test "$(wc -l <"$work/err")" -eq 1
test "$(cat "$SERV_TEST_CALLS")" = 'systemctl --user show -p FragmentPath example.service
systemctl --user is-active --quiet example.service'

rc=0
SERV_TEST_ACTIVE=0 run is-active example.service || rc=$?
test "$rc" -eq 3
test "$(cat "$SERV_TEST_CALLS")" = 'systemctl is-active --quiet example.service'

# Model a host with run0 but no sudo; preview must not invoke either helper.
(
    set +u
    . "$(dirname "$serv")/epm-sh-functions"
    check_su_root() { :; }
    is_root() { return 1; }
    is_command() { [ "$1" = run0 ]; }
    SUDO_TESTED='' SUDO_CMD=sudo DISTRNAME=ALTLinux
    set_sudo preview
    if [ -r /dev/tty ] && [ -w /dev/tty ] ; then
        test "$SUDO" = run0
    else
        test "$SUDO" = sudo
    fi
)

printf '%s\n' 'serv --show-command-only: PASS'

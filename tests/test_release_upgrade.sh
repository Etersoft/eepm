#!/bin/bash
# Exercise release switching with isolated repository files and mocked package operations.
set -e
SHAREDIR="$(cd "$(dirname "$0")/../bin" && pwd)"
CONFIGDIR="$(cd "$SHAREDIR/../etc" && pwd)"
TESTDIR="$(mktemp -d)"
trap 'rm -rf "$TESTDIR"' EXIT
mkdir -p "$TESTDIR/macros.d"
APT_ALL_SOURCES_LIST="$TESTDIR/sources.list"
BASEDISTRNAME=alt
FULLDISTRNAME=ALTLinux
load_helper() { :; }
. "$SHAREDIR/epm-sh-altlinux"
. "$SHAREDIR/epm-repo"
fatal() { echo "FATAL: $*" >&2; exit 1; }
info() { :; }
warning() { :; }
confirm_info() { :; }
assure_root() { :; }
is_alt_atomic() { return 1; }
__alt_dnf_uses_apt_sources() { return 1; }
regexp_subst() { sed -E -i "$1" "$2"; }
. "$SHAREDIR/epm-repomirrors"
. "$SHAREDIR/epm-repochange"
. "$SHAREDIR/epm-release_downgrade"
# Redirect all hardcoded RPM macro paths, including those in the upgrade flow.
for helper in epm-repofix epm-release_upgrade ; do
    sed "s|/etc/rpm/macros.d|$TESTDIR/macros.d|g" "$SHAREDIR/$helper" > "$TESTDIR/$helper"
    . "$TESTDIR/$helper"
done
__alt_repofix() { __alt_replace_sign_name '[alt]'; }
write_repo() { echo "rpm [p11] https://mirror.yandex.ru/altlinux${REPO_SEPARATOR:- }$1/x86_64 classic" > "$APT_ALL_SOURCES_LIST"; }
epm()
{
    [ "$1" != --quiet ] || shift
    case "$*" in
        'repo list') cat "$APT_ALL_SOURCES_LIST" ;;
        'repo change etersoft')
            __ALT_MIRROR_DB=''
            local pattern
            pattern="$(__alt_mirror_change_pattern etersoft)"
            __subst_with_repo_url "$(cat "$APT_ALL_SOURCES_LIST")" "$pattern" > "$TESTDIR/changed"
            mv "$TESTDIR/changed" "$APT_ALL_SOURCES_LIST"
            ;;
        'installed apt-conf-branch'|'installed apt-conf-deferred') return 0 ;;
        installed*|query*|qf*) return 1 ;;
        install*|upgrade)
            # Simulate apt-conf-sisyphus replacing repositories during a transaction.
            if [ "${SIMULATE_OVERWRITE:-}" = yes ]; then write_repo Sisyphus; fi
            ;;
        *downgrade)
            if [ "${EXPECT_DEFERRED:-}" = yes ]; then assert_deferred; fi
            ;;
    esac
    return 0
}
assert_deferred()
{
    grep -q 'https://download.etersoft.ru/pub Etersoft/Sisyphus/Deferred/x86_64 classic' "$APT_ALL_SOURCES_LIST" || fatal 'Deferred URL missing'
    ! grep -q 'ALTLinux/Sisyphus\|altlinux Sisyphus' "$APT_ALL_SOURCES_LIST" || fatal 'Sisyphus repo remains'
}
# Unknown targets must fail before asking for root or changing any sources.
(
    assure_root() { touch "$TESTDIR/asked-for-root"; }
    EPM_YUM_REPOS_DIR="$TESTDIR/yum.repos.d"
    mkdir "$EPM_YUM_REPOS_DIR"
    echo '[p10]' > "$EPM_YUM_REPOS_DIR/alt-p10.repo"
    write_repo p10/branch
    cp "$APT_ALL_SOURCES_LIST" "$TESTDIR/original"
    for target in p99 p11. p11f c10f9 'p10 p11' $'p11\np99' ; do
        for PMTYPE in apt-rpm dnf5-rpm ; do
            if (epm_repo switch "$target") >"$TESTDIR/error" 2>&1 ; then
                fatal "$PMTYPE accepted unknown branch $target"
            fi
            grep -q -- '--list' "$TESTDIR/error"
            [ ! -e "$TESTDIR/asked-for-root" ]
            cmp "$TESTDIR/original" "$APT_ALL_SOURCES_LIST"
            grep -Fxq '[p10]' "$EPM_YUM_REPOS_DIR/alt-p10.repo"
        done
    done
)
# A bad branch left by a previous version must still be replaceable.
write_repo p99/branch
epm_repo switch p11 >/dev/null || fatal "Switch from p99 failed"
grep -Fq 'p11/branch/x86_64' "$APT_ALL_SOURCES_LIST"
# Preserve numbered targets used by release upgrades and downgrades.
targets="$(quiet=1 epm_repo switch --list)"
for target in p7 c7 c8.2 c9f2 c10f3 c11f1 ; do
    [[ " $targets " == *" $target "* ]] || fatal "Missing switch target $target"
    epm_repo switch "$target" >/dev/null || fatal "Switch to $target failed"
    grep -Fq "$target/branch/x86_64" "$APT_ALL_SOURCES_LIST"
done
for REPO_SEPARATOR in " " / ; do
for branch in p10/branch p11/branch Sisyphus ; do
    write_repo "$branch"
    epm_reposwitch Deferred >/dev/null || fatal "Switch failed"
    assert_deferred
    epm_reposwitch deferred >/dev/null || fatal "Switch failed"
    assert_deferred
    grep -qx '%_priority_distbranch sisyphus' "$TESTDIR/macros.d/priority_distbranch"
    epm_reposwitch p11 >/dev/null || fatal "Switch failed"
    grep -q 'ALTLinux/p11/branch/x86_64' "$APT_ALL_SOURCES_LIST"
done
done
REPO_SEPARATOR=" "
write_repo Sisyphus
for pair in deferred-testing:BETA deferred-unstable:DEVEL deferred: deferred-testing:BETA ; do
    suffix="${pair#*:}"
    epm_repo switch "${pair%:*}" >/dev/null || fatal "Switch failed"
    grep -Fq "Etersoft/Sisyphus/Deferred${suffix:+_$suffix}/x86_64 classic" "$APT_ALL_SOURCES_LIST"
    [ "$(__detect_alt_release_by_repo)" = Deferred ]
done
if (epm_repo switch deferred-unknown) 2>/dev/null ; then fatal 'Accepted unknown channel'; fi
grep -Fq 'Deferred_BETA/x86_64' "$APT_ALL_SOURCES_LIST"
epm_reposwitch Sisyphus >/dev/null || fatal "Switch failed"
grep -Fq 'ALTLinux/Sisyphus/x86_64' "$APT_ALL_SOURCES_LIST"
packages="$(get_fix_release_pkg --force Deferred)"
for package in apt-conf-sisyphus apt-conf-branch- apt-conf-deferred- branding-alt-sisyphus-release alt-os-release ; do
    echo "$packages" | grep -qx "$package"
done
! echo "$packages" | grep -qx 'altlinux-release-deferred'
# Reproduce an already installed apt-conf-sisyphus during preparation:
# rolling targets must never try to replace it with apt-conf-branch.
(
    docmd()
    {
        echo "$*" >> "$TESTDIR/preparation"
        [ "$*" != 'epm installed apt-conf-branch' ]
    }
    for TO in Deferred Sisyphus p11 ; do
        : > "$TESTDIR/preparation"
        __p11_upgrade_fix || fatal 'Preparation failed'
        if [ "$TO" = p11 ] ; then
            grep -qx 'epm install apt-conf-branch' "$TESTDIR/preparation" || fatal 'Missing stable branch configuration'
        elif grep -q 'apt-conf-branch' "$TESTDIR/preparation" ; then
            fatal "Attempted to replace Sisyphus configuration for $TO"
        fi
        grep -qx 'epm remove libcrypto10 libssl10' "$TESTDIR/preparation" || fatal 'OpenSSL workaround was skipped'
    done
)

# Run the real upgrade orchestration; package commands never reach the host.
docmd() { "$@"; }
try_change_alt_repo() { :; }
end_change_alt_repo() { :; }
__p11_upgrade_fix() { :; }
__check_system() { :; }
SIMULATE_OVERWRITE=yes
EXPECT_DEFERRED=yes
for branch in p8 p9 p10 p11 Sisyphus Deferred ; do
    write_repo Sisyphus
    __switch_alt_to_distro "$branch" Deferred >/dev/null || fatal "Upgrade failed"
    assert_deferred
done
# Detect current repositories independently of the installed release package.
for branch in p10 p11 c10f2 ; do
    write_repo "$branch/branch"
    [ "$(__detect_alt_release_by_repo)" = "$branch" ]
done
write_repo Sisyphus
[ "$(__detect_alt_release_by_repo)" = Sisyphus ]
echo 'rpm [alt] https://download.etersoft.ru/pub Etersoft/Sisyphus/Deferred/noarch classic' > "$APT_ALL_SOURCES_LIST"
echo '  # rpm [p11] https://mirror.yandex.ru/altlinux p11/branch/x86_64 classic' >> "$APT_ALL_SOURCES_LIST"
[ "$(__detect_alt_release_by_repo)" = Deferred ]
echo 'rpm [p11] https://mirror.yandex.ru/altlinux p11/branch/x86_64 classic' >> "$APT_ALL_SOURCES_LIST"
if __detect_alt_release_by_repo >/dev/null; then fatal 'Mixed repositories must not identify a single release'; fi

# A resumed upgrade must reach the target switch before any package transaction.
# Keep the original FROM to simulate stale branding and an explicitly supplied source.
SIMULATE_OVERWRITE=''
docmd() { echo "$*" >> "$TESTDIR/steps"; }
__switch_repo_to() { echo "switch $*" >> "$TESTDIR/steps"; }
for transition in 'p11 Deferred' 'p10 Deferred' 'Deferred Deferred' 'Sisyphus Deferred' 'p10 p11' 'p9 p10' 'c10f1 c10f2' 'p8 Sisyphus' 'p9 Sisyphus' 'p10 Sisyphus' 'p11 Sisyphus' 'Deferred Sisyphus' 'Sisyphus Sisyphus' ; do
    read -r source target <<< "$transition"
    case "$target" in
        Sisyphus) write_repo Sisyphus ;;
        Deferred) echo 'rpm [alt] https://download.etersoft.ru/pub Etersoft/Sisyphus/Deferred/x86_64 classic' > "$APT_ALL_SOURCES_LIST" ;;
        *) write_repo "$target/branch" ;;
    esac
    : > "$TESTDIR/steps"
    __switch_alt_to_distro "$source" "$target" || fatal 'Resume failed'
    [ "$(sed -n '2p' "$TESTDIR/steps")" = "switch $target" ] || fatal "Old repository preparation ran for $transition"
    grep -q '^epm .*upgrade$' "$TESTDIR/steps" || fatal 'Target upgrade was skipped'
done
# A fresh transition still prepares the old repository before switching.
write_repo p11/branch
: > "$TESTDIR/steps"
__switch_alt_to_distro p11 Deferred || fatal 'Fresh upgrade failed'
[ "$(sed -n '2p' "$TESTDIR/steps")" = 'epm upgrade' ] || fatal 'Fresh upgrade preparation was skipped'
grep -q '^switch Deferred$' "$TESTDIR/steps"

# A fresh Sisyphus transition still upgrades from the source repository first.
for source in p8 p9 p10 p11 Deferred ; do
    if [ "$source" = Deferred ] ; then
        echo 'rpm [alt] https://download.etersoft.ru/pub Etersoft/Sisyphus/Deferred/x86_64 classic' > "$APT_ALL_SOURCES_LIST"
    else
        write_repo "$source/branch"
    fi
    : > "$TESTDIR/steps"
    __switch_alt_to_distro "$source" Sisyphus || fatal 'Fresh Sisyphus upgrade failed'
    sed '/^switch Sisyphus$/q' "$TESTDIR/steps" | grep -qx 'epm upgrade' || fatal 'Source upgrade was skipped'
    grep -qx 'switch Sisyphus' "$TESTDIR/steps"
done

# Both commands accept both spellings in the target and explicit source.
assure_safe_run() { :; }
BASEDISTRNAME=alt
PMTYPE=apt-rpm
for command in epm_release_upgrade epm_release_downgrade ; do
    for arg in Deferred deferred Sisyphus sisyphus ; do
        case "$arg" in
            [Dd]eferred) expected_target=Deferred ;;
            [Ss]isyphus) expected_target=Sisyphus ;;
        esac
        (
            DISTRVERSION=p11
            write_repo p11/branch
            : > "$TESTDIR/steps"
            "$command" "$arg"
            grep -qx "switch $expected_target" "$TESTDIR/steps" || fatal "Wrong target for $command $arg"
        )
        (
            DISTRVERSION=p11
            write_repo p11/branch
            : > "$TESTDIR/steps"
            "$command" "$arg" p10
            grep -qx 'switch p10' "$TESTDIR/steps" || fatal "Wrong transition for $command $arg p10"
        )
    done
    (
        DISTRVERSION=sisyphus
        confirm_info() { [ "$FROM" = Deferred ] || fatal 'Failed to detect Deferred from repositories'; }
        echo 'rpm [alt] https://download.etersoft.ru/pub Etersoft/Sisyphus/Deferred/x86_64 classic' > "$APT_ALL_SOURCES_LIST"
        : > "$TESTDIR/steps"
        "$command" deferred
        [ "$(sed -n '2p' "$TESTDIR/steps")" = 'switch Deferred' ]
    )
done

# Ximper switches repositories without replacing its APT configuration or branding.
(
    FULLDISTRNAME="Etersoft Ximper"
    DISTRVERSION=Sisyphus
    write_repo Sisyphus
    : > "$TESTDIR/steps"
    epm_release_downgrade Deferred
    grep -qx 'switch Deferred' "$TESTDIR/steps"
    grep -qx 'epm --no-remove downgrade' "$TESTDIR/steps"
    grep -qx 'epm --no-remove update-kernel' "$TESTDIR/steps"
    if grep -Eq '^epm (install|fix|upgrade|remove)( |$)' "$TESTDIR/steps" ; then
        fatal 'Ximper entered the generic release package replacement'
    fi
)

# Suggestions use only valid transitions and do not start package operations.
warning() { eval "echo \"$*\"" >&2; }
for command in epm_release_upgrade epm_release_downgrade ; do
    for typo in DefERed sisyphsu ; do
        case "$typo" in
            DefERed) expected_target=Deferred ;;
            sisyphsu) expected_target=Sisyphus ;;
        esac
        DISTRVERSION=p11
        write_repo p11/branch
        : > "$TESTDIR/steps"
        if ("$command" "$typo") > "$TESTDIR/output" 2>&1 ; then
            fatal "$command accepted an invalid target"
        fi
        grep -qx "Did you mean one of these targets? $expected_target" "$TESTDIR/output"
        [ ! -s "$TESTDIR/steps" ]
    done
    DISTRVERSION=c10f2
    write_repo c10f2/branch
    : > "$TESTDIR/steps"
    if ("$command" c10f) > "$TESTDIR/output" 2>&1 ; then
        fatal "$command accepted an incomplete target"
    fi
    grep -qx 'Did you mean one of these targets? c10f3' "$TESTDIR/output"
    [ ! -s "$TESTDIR/steps" ]
done
echo 'All release-upgrade and release-downgrade tests passed.'

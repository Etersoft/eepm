#!/usr/bin/env bash
#
# Copyright (C) 2012-2023  Etersoft
# Copyright (C) 2012-2023  Vitaly Lipatov <lav@etersoft.ru>
#
# This program is free software: you can redistribute it and/or modify
# it under the terms of the GNU Affero General Public License as published by
# the Free Software Foundation, either version 3 of the License, or
# (at your option) any later version.
#
# This program is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
# GNU Affero General Public License for more details.
#
# You should have received a copy of the GNU Affero General Public License
# along with this program. If not, see <http://www.gnu.org/licenses/>.
#

PROGNAME="$(basename "$0")"
[ -n "$EPMCURDIR" ] || export EPMCURDIR="$(pwd)"
CMDENV="/usr/bin/env"
[ -x "$CMDENV" ] && CMDSHELL="/usr/bin/env bash" || CMDSHELL="$SHELL"
# Resolve symlinks to find real script location
# is_command is not yet available
if type realpath >/dev/null 2>/dev/null ; then
    PROGDIR="$(dirname "$(realpath "$0")")"
elif type readlink >/dev/null 2>/dev/null && readlink -f "$0" >/dev/null 2>/dev/null ; then
    PROGDIR="$(dirname "$(readlink -f "$0")")"
else
    PROGDIR="$(dirname "$0")"
fi
if [ "$0" = "/dev/stdin" ] || [ "$0" = "sh" ] ; then
    PROGDIR=""
    PROGNAME=""
fi

# will replaced with /usr/share/eepm during install
SHAREDIR="$PROGDIR"
# will replaced with /etc/eepm during install
CONFIGDIR="$PROGDIR/../etc"

export EPMVERSION="3.64.77"

# package, single (file), pipe, git
EPMMODE="package"
[ "$SHAREDIR" = "$PROGDIR" ] && EPMMODE="single"
[ "$EPMVERSION" = "@""VERSION""@" ] && EPMMODE="git"
[ "$PROGNAME" = "" ] && EPMMODE="pipe"

if [ "$EPMMODE" = "git" ] ; then
    EPMVERSION="$(head "$PROGDIR/../eepm.spec" | grep "^Version: " | sed -e 's|Version: ||' )"
fi

load_helper()
{
    local shieldname="loaded$(echo "$1" | sed -e 's|-||g')"
    # already loaded
    eval "[ -n \"\$$shieldname\" ]" && debug 'Already loaded' $1 && return

    local CMD="$SHAREDIR/$1"
    # do not use fatal() here, it can be initial state
    if [ ! -r "$CMD" ] ; then
        message 'FATAL: Have no $CMD helper file'
        [ "$1" = "epm-play" ] && message 'Install eepm-play package to use epm play command.'
        exit 1
    fi
    eval "$shieldname=1"
    # shellcheck disable=SC1090
    . $CMD
}



# File bin/epm-sh-functions:



inputisatty()
{
    # check stdin
    #tty -s 2>/dev/null
    test -t 0
}

isatty()
{
    # check stdout
    test -t 1
}

isatty2()
{
    # check stderr
    test -t 2
}

check_tty()
{
    isatty2 || return

    # Set a sane TERM required for tput
    [ -n "$TERM" ] || TERM=dumb
    export TERM

    check_core_commands

    # grep -E from busybox may not --color
    # grep -E from MacOS print help to stderr
    if grep -E --help 2>&1 | grep -q -- "--color" ; then
        export EGREPCOLOR="--color"
    fi

    is_command tput || return
    # FreeBSD does not support tput -S
    echo | a= tput -S >/dev/null 2>/dev/null || return
    USETTY="tput -S"
}

: ${BLACK:=0} ${RED:=1} ${GREEN:=2} ${YELLOW:=3} ${BLUE:=4} ${MAGENTA:=5} ${CYAN:=6} ${WHITE:=7}

set_boldcolor()
{
    [ -n "$USETTY" ] || return
    {
        echo bold
        echo setaf $1
    } | $USETTY
}

set_color()
{
    [ -n "$USETTY" ] || return
    {
        echo setaf $1
    } | $USETTY
}

restore_color()
{
    [ -n "$USETTY" ] || return
    {
        echo op; # set Original color Pair.
        echo sgr0; # turn off all special graphics mode (bold in our case).
    } | $USETTY
}

is_osc8_supported()
{
    # Return cached result
    [ -n "$__OSC8_SUPPORTED" ] && return 0
    [ -n "$__OSC8_NOT_SUPPORTED" ] && return 1
    # Check terminal
    if [ -z "$USETTY" ] ; then
        __OSC8_NOT_SUPPORTED=1 ; return 1
    fi
    # VTE-based terminals (GNOME Terminal, Tilix, etc.)
    if [ -n "$VTE_VERSION" ] && [ "$VTE_VERSION" -ge 5000 ] 2>/dev/null ; then
        __OSC8_SUPPORTED=1 ; return 0
    fi
    # iTerm2
    [ "$TERM_PROGRAM" = "iTerm.app" ] && { __OSC8_SUPPORTED=1 ; return 0 ; }
    # Windows Terminal
    [ -n "$WT_SESSION" ] && { __OSC8_SUPPORTED=1 ; return 0 ; }
    # Konsole
    [ -n "$KONSOLE_VERSION" ] && { __OSC8_SUPPORTED=1 ; return 0 ; }
    # kitty
    [ -n "$KITTY_WINDOW_ID" ] && { __OSC8_SUPPORTED=1 ; return 0 ; }
    # foot
    { [ "$TERM" = "foot" ] || [ "$TERM" = "foot-extra" ] ; } && { __OSC8_SUPPORTED=1 ; return 0 ; }
    # WezTerm
    [ "$TERM_PROGRAM" = "WezTerm" ] && { __OSC8_SUPPORTED=1 ; return 0 ; }
    __OSC8_NOT_SUPPORTED=1
    return 1
}

make_osc8_link()
{
    local url="$1"
    local text="$2"
    if is_osc8_supported ; then
        printf '\033]8;;%s\033\\%s\033]8;;\033\\' "$url" "${text:-$url}"
    elif [ -n "$text" ] ; then
        printf '%s (%s)' "$text" "$url"
    else
        printf '%s' "$url"
    fi
}

echover()
{
    [ -z "$verbose" ] && return
    echog "$*" >&2
}

echon()
{
    # default /bin/sh on MacOS does not recognize -n
    echo -n "$*" 2>/dev/null || a= /bin/echo -n "$*"
}


showcmd()
{
    if [ -z "$quiet" ] ; then
        set_boldcolor $GREEN
        local PROMTSIG="\$"
        is_root && PROMTSIG="#"
        echo " $PROMTSIG $*" | tr '\t' ' '
        restore_color
    fi >&2
}

echocmd()
{
    set_boldcolor $GREEN
    local PROMTSIG="\$"
    is_root && PROMTSIG="#"
    echo -n "$PROMTSIG $*"
    restore_color
}

docmd()
{
    showcmd "$*$EXTRA_SHOWDOCMD"
    "$@"
}

docmd_foreach()
{
    local cmd pkg
    cmd="$1"
    #showcmd "$@"
    shift
    for pkg in "$@" ; do
        docmd $cmd $pkg
    done
}

sudorun()
{
    set_sudo
    if [ -z "$SUDO" ] ; then
        "$@"
        return
    fi
    $SUDO "$@"
}

sudocmd()
{
    set_sudo
    [ -n "$SUDO" ] && showcmd "$SUDO $*" || showcmd "$*"
    sudorun "$@"
}

sudocmd_dnf()
{
    sudocmd $DNFCMD $(subst_option dryrun --assumeno) "$@"
    local RES=$?
    [ -n "$dryrun" ] && return 0
    return $RES
}

sudocmd_foreach()
{
    local cmd pkg
    cmd="$1"
    #showcmd "$@"
    shift
    for pkg in "$@" ; do
        # don't quote $cmd here: it can be a command with an args
        sudocmd $cmd $pkg || return
    done
}

make_filepath()
{
    local i
    for i in "$@" ; do
        [ -f "$i" ] || continue
        echo "$i" | grep -q "/" && echo "$i" && continue
        echo "./$i"
    done
}

get_firstarg()
{
    echon "$1"
}

get_lastarg()
{
    local lastarg
    eval "lastarg=\${$#}"
    echon "$lastarg"
}

isnumber()
{
    echo "$*" | filter_strip_spaces | grep -q "^[0-9]\+$"
}

rhas()
{
    echo "$1" | grep -E -q -- "$2"
}

rihas()
{
    echo "$1" | grep -E -i -q -- "$2"
}

startwith()
{
    # rhas "$1" "^$2"
    [ "${1:0:${#2}}" = "$2" ]
    #[[ "$1" = ${2}* ]]
}

is_abs_path()
{
    #echo "$1" | grep -q "^/"
    startwith "$1" "/"
}

is_dirpath()
{
    [ "$1" = "." ] && return $?
    # rhas "$1" "/"
    startwith "$1" "/"
}

is_wildcard()
{
    echo "$1" | grep -q "[*?]" && return
    echo "$1" | grep -q "\[.*\]" && return
}

filter_strip_spaces()
{
        # possible use just
        #xargs echo
        sed -e "s| \+| |g" | \
                sed -e "s|^ ||" | sed -e "s| \$||"
}

strip_spaces()
{
        echo "$*" | filter_strip_spaces
}

firstupper()
{
    # FIXME: works with GNU sed only
    echo "$*" | sed 's/.*/\u&/'
}

tolower()
{
    # tr is broken in busybox (checked with OpenWrt)
    #echo "$*" | tr "[:upper:]" "[:lower:]"
    echo "$*" | awk '{print tolower($0)}'
}

firstword()
{
        echo "$*" | awk '{print $1}'
}

lastword()
{
        echo "$*" | xargs -n1 echo 2>/dev/null | tail -n1
}

sed_escape()
{
    echo "$*" | sed -e 's|[][()$*.^|/]|\\&|g'
}

sed_escape_relaxed()
{
    echo "$*" | sed -e 's|[][()$*.^|]|\\&|g' -e 's|[/ ]\+|[/ ][/ ]*|g'
}


subst_option()
{
    eval "[ -n \"\$$1\" ]" && echo "$2" || echo "$3"
}

exp_with_rpm_version()
{
    sed -e 's|\([^ =]\)=\([^ ]\)|\1-\2|g'
}

store_output()
{
    # use make_temp_file from etersoft-build-utils
    RC_STDOUT="$(mktemp)" || fatal
    remove_on_exit $RC_STDOUT
    local CMDSTATUS=$RC_STDOUT.pipestatus
    echo 1 >$CMDSTATUS
    #RC_STDERR=$(mktemp)
    ( LC_ALL=C $@ 2>&1 ; echo $? >$CMDSTATUS ) | tee $RC_STDOUT
    return "$(cat $CMDSTATUS)"
    # bashism
    # http://tldp.org/LDP/abs/html/bashver3.html#PIPEFAILREF
    #return $PIPESTATUS
}

showcmd_store_output()
{
    showcmd "$@"
    store_output "$@"
}

clean_store_output()
{
    rm -f $RC_STDOUT $RC_STDOUT.pipestatus
}

epm()
{
    if [ "$EPMMODE" = "pipe" ] ; then
        epm_main --inscript "$@"
        return
    fi

    # run epm again to full initialization
    local bashopt=''
    [ -n "$debug" ] && bashopt='-x'

    $CMDSHELL $bashopt $PROGDIR/$PROGNAME --inscript "$@"
}

sudoepm()
{
    [ "$EPMMODE" = "pipe" ] && fatal "Can't use sudo epm call from the piped script"

    local bashopt=''
    [ -n "$debug" ] && bashopt='-x'

    sudorun $CMDSHELL $bashopt $PROGDIR/$PROGNAME --inscript "$@"
}

echog()
{
	if [ "$1" = "-n" ] ; then
		shift
		[ -n "$1" ] && eval_gettext "$*"
	else
		[ -n "$1" ] && eval_gettext "$*"
		echo
	fi
}

message()
{
    echog "$*"
}


__promo_message()
{
    local PROMOMESSAGE="$EPMPROMOMESSAGE"
    if [ -z "$PROMOMESSAGE" ] ; then
        local tg_link=$(make_osc8_link "https://t.me/useepm")
        local max_link=$(make_osc8_link "https://max.eepm.ru")
        local matrix_link=$(make_osc8_link "https://matrix.eepm.ru")
        PROMOMESSAGE=" (you can discuss this problem (epm $EPMVERSION on $DISTRNAME/$DISTRVERSION) in Telegram: $tg_link, MAX: $max_link, Matrix: $matrix_link)"
    fi
    echo "$PROMOMESSAGE"
}

fatal()
{
    set_color $RED >&2
    echog -n "ERROR: " >&2
    restore_color >&2
    echog "$* $(__promo_message)" >&2
    exit 1
}

fixme()
{
    set_color $RED >&2
    echo -n "ERROR: " >&2
    restore_color >&2
    echog "$* $(__promo_message)" >&2
    exit 1
}

debug()
{
    [ -z "$debug" ] && return

    set_color $YELLOW >&2
    echog -n "WARNING: " >&2
    restore_color >&2
    echog "$*" >&2
}


warning()
{
    set_color $YELLOW >&2
    echog -n "WARNING: " >&2
    restore_color >&2
    echog "$*" >&2
}

fatal_warning()
{
    [ -n "$force" ] || fatal "$@"
    warning "$@"
}

info()
{
    [ -n "$quiet" ] && return

    # print message to stderr if stderr forwarded to (a file)
    if isatty2 ; then
        isatty || return 0
        echog "$*"
    else
        echog "$*" >&2
    fi
}


check_su_root()
{
    #[ "$BASEDISTRNAME" = "alt" ] || return 0

    is_root || return 0

    echo "$PATH" | grep -q "/usr/sbin" && return 0

    fatal "There is missed /usr/sbin path in PATH. Probably you have used 'su' without '-' to get root access. Use 'esu' or 'su -' command to get root permissions."
}


SUDO_TESTED=''
SUDO_CMD='sudo'
set_sudo()
{
    local nofail="$1"

    # cache the result
    [ -n "$SUDO_TESTED" ] && return "$SUDO_TESTED"
    SUDO_TESTED="0"

    SUDO=""
    # skip SUDO if disabled
    [ -n "$EPMNOSUDO" ] && return
    if [ "$DISTRNAME" = "Cygwin" ] || [ "$DISTRNAME" = "Windows" ] ; then
        # skip sudo using on Windows
        return
    fi

    check_su_root

    # if we are root, do not need sudo
    is_root && return

    # start error section
    SUDO_TESTED="1"

    if is_command doas && ! is_command sudo > /dev/null 2>&1 ; then
        SUDO="doas"
        SUDO_TESTED="0"
        return "$SUDO_TESTED"
    fi

    if [ "$nofail" = "preview" ] ; then
        # Show the intended escalation without invoking sudo or asking for credentials.
        SUDO="$SUDO_CMD"
        if ! is_command $SUDO_CMD && is_command run0 && [ -r /dev/tty ] && [ -w /dev/tty ] ; then
            SUDO="run0"
        fi
        SUDO_TESTED="0"
        return 0
    fi

    if ! is_command $SUDO_CMD ; then
        if is_command run0 && [ -r /dev/tty ] && [ -w /dev/tty ] ; then
            SUDO="run0"
            SUDO_TESTED="0"
            return "$SUDO_TESTED"
        fi
        [ "$nofail" = "nofail" ] || SUDO="fatal 'For this operation run epm under root, or configure sudo (http://altlinux.org/sudo), doas or run0'"
        SUDO_TESTED="2"
        return "$SUDO_TESTED"
    fi

    # if /dev/tty is available, sudo can ask for password (it opens /dev/tty directly)
    if [ -r /dev/tty ] && [ -w /dev/tty ] ; then
        if ! $SUDO_CMD -n true ; then
            # show message only if stderr is a tty (otherwise it might be lost)
            isatty2 && info "Please enter sudo user password to use sudo for all privileged operations in the current session." >&2
            if ! $SUDO_CMD -l >/dev/null ; then
                [ "$nofail" = "nofail" ] || SUDO="fatal 'For this operation run epm under root, or install and tune sudo (http://altlinux.org/sudo)'"
                SUDO_TESTED="3"
                return "$SUDO_TESTED"
            fi
        fi
    else
        # TODO: check user_can_sudo in https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh
        # use sudo if one is tuned and tuned without password
        # hack: check twice
        $SUDO_CMD -l -n >/dev/null 2>/dev/null
        if ! $SUDO_CMD -l -n >/dev/null 2>/dev/null ; then
            [ "$nofail" = "nofail" ] || SUDO="fatal 'Can't use sudo (only passwordless sudo is supported here). Please run epm under root or check http://altlinux.org/sudo '"
            SUDO_TESTED="4"
            return "$SUDO_TESTED"
        fi
    fi

    SUDO_TESTED="0"
    # FIXME: does not work: sudo -- VARIABLE=some command
    SUDO="$SUDO_CMD"
    #SUDO="$SUDO_CMD --"
    # check for < 1.7 version which do not support -- (and --help possible too)
    #$SUDO_CMD -h 2>/dev/null | grep -q "  --" || SUDO="$SUDO_CMD"

}

sudo_allowed()
{
    set_sudo nofail
}

APTCACHE=''
set_aptcache()
{
    [ -n "$APTCACHE" ] && return 0
    APTCACHE='apt-cache'
    is_root && return 0
    [ -d /var/cache/apt ] || return 0
    [ -r /var/cache/apt/pkgcache.bin ] && return 0
    # temporary apt config (-c) has its own cache
    [ -n "$__EPM_APT_REPO_OPTIONS" ] && return 0
    # -N: do not extend the cached sudo password (sudo >= 1.9; with older sudo the check fails)
    if [ -z "$EPMNOSUDO" ] && is_command $SUDO_CMD && $SUDO_CMD -n -N true 2>/dev/null ; then
        APTCACHE="$SUDO_CMD -n -N apt-cache"
        return 0
    fi
    [ "$1" = "--tmpcache" ] || return 0
    [ -z "$APT_CONFIG" ] || return 0
    local dir
    dir="$(mktemp -d "${BIGTMPDIR:-/var/tmp}/eepm-apt-cache.XXXXXX")" || return 0
    remove_on_exit "$dir"
    printf 'Dir::Cache::pkgcache "%s";\nDir::Cache::srcpkgcache "%s";\n' "$dir/pkgcache.bin" "$dir/srcpkgcache.bin" > "$dir/apt.conf" || return 0
    export APT_CONFIG="$dir/apt.conf"
}

withtimeout()
{
    local TO=$(print_command_path timeout || print_command_path gtimeout)
    if [ -x "$TO" ] ; then
        $TO "$@"
        return
    fi
    # fallback: no timeout cmd (e.g. busybox built without applet) — drop time arg and run without timeout
    warning "timeout command is missed, running without timeout"
    shift
    "$@"
}

set_eatmydata()
{
    # don't use eatmydata (useless)
    return 0
    # skip if disabled
    [ -n "$EPMNOEATMYDATA" ] && return
    # use if possible
    is_command eatmydata || return
    set_sudo
    # FIXME: check if SUDO already has eatmydata
    [ -n "$SUDO" ] && SUDO="$SUDO eatmydata" || SUDO="eatmydata"
    [ -n "$verbose" ] && info "Uwaga! eatmydata is installed, we will use it for disable all sync operations."
    return 0
}

__get_package_for_command()
{
    case "$1" in
        equery|revdep-rebuild)
            echo 'gentoolkit'
            ;;
        update-kernel|remove-old-kernels)
            echo 'update-kernel'
            ;;
    esac
}

has_tty()
{
    ( : </dev/tty ) 2>/dev/null
}

read_tty() {
    if has_tty ; then
        read -r "$@" </dev/tty
    else
        read -r "$@"
    fi
}

confirm() {
    local response
    local prompt
    if [ -n "$1" ] ; then
        prompt="$(eval_gettext "$1")"
    else
        prompt="$(eval_gettext "Are you sure? [y/N]")"
    fi
    printf "%s " "$prompt" >&2
    read_tty response || return 1
    case $response in
        [yY][eE][sS]|[yY])
            true
            ;;
        *)
            false
            ;;
    esac
}

confirm_yes() {
    local response
    local prompt
    if [ -n "$1" ] ; then
        prompt="$(eval_gettext "$1")"
    else
        prompt="$(eval_gettext "Are you sure? [Y/n]")"
    fi
    printf "%s " "$prompt" >&2
    read_tty response || return 1
    case $response in
        [nN][oO]|[nN])
            false
            ;;
        *)
            true
            ;;
    esac
}


confirm_info()
{
    info "$*" >&2
    [ -n "$non_interactive" ] && return
    confirm "Are you sure? [y/N]" && return
    has_tty || [ -t 0 ] || fatal 'There is no terminal to ask for confirmation. Use --auto to confirm automatically.'
    fatal "Exiting"

}


is_root()
{
    local EFFUID="$(id -u)"
    [ "$EFFUID" = "0" ]
}

assure_root()
{
    is_root || fatal "run me only under root"
}

check_su_access()
{
    is_command su && return
    [ ! -f /bin/su ] && warning "/bin/su is missed. Try install su package (http://altlinux.org/su)." && return 1
    local group="$(stat -c '%G' /bin/su)" || fatal
    warning "Check if you are in $group group to have access to su command."
    return 1
}

check_sudo_access()
{
    is_command sudo && return
    local cmd=''
    local i
    for i in /bin/sudo /usr/bin/sudo ; do
        [ -f $i ] && cmd="$i"
    done
    [ ! -f "$cmd" ] && warning "sudo command is missed. Try install sudo package (http://altlinux.org/sudo)." && return 1
    local group="$(stat -c '%G' "$cmd")" || fatal
    warning "Check if you are in $group group to have access to sudo command."
    return 1
}

check_sudo_access_only()
{
    is_command sudo && return
    local cmd=''
    local i
    for i in /bin/sudo /usr/bin/sudo ; do
        [ -f $i ] && cmd="$i"
    done
    [ ! -f "$cmd" ] && return 1
    local group="$(stat -c '%G' "$cmd")" || fatal
    warning "sudo command is presence, but is not accessible for you. Check if you are in $group group to have access to sudo command."
    return 1
}

esu()
{
    if is_root ; then
        if [ -n "$*" ] ; then
            [ -n "$quiet" ] || showcmd "$*"
            exec "$@"
        else
            # just shell
            showcmd "su -"
            a= exec su -
        fi
    fi

    set_pm_type



    escape_args()
    {
        local output=''
        while [ -n "$1" ] ; do
            if has_space "$1" ; then
                [ -n "$output" ] && output="$output '$1'" || output="'$1'"
            else
                [ -n "$output" ] && output="$output $1" || output="$1"
            fi
            shift
        done
        echo "$output"
    }

    escaped="$(escape_args "$@")"

    check_sudo_access_only
    # sudo is not accessible, will ask root password
    if ! set_sudo ; then
        check_su_access
        #info "Enter root password:"
        if [ -n "$*" ] ; then
            [ -n "$quiet" ] || showcmd "su - -c $escaped"
            a= exec su - -c "$escaped"
        else
            # just shell
            showcmd "su -"
            a= exec su -
        fi
    fi

    check_sudo_access

    #info "You can be asked about your password:"
    if [ -n "$*" ] ; then
        [ -n "$quiet" ] || showcmd "$SUDO su - -c $escaped"
        $SUDO su - -c "$escaped"
    else
        showcmd "$SUDO su -"
        $SUDO su -
    fi
}

__escape_regex_special()
{
    # escape: \ . ^ $ ( ) [ ] { } +
    # keep | for OR patterns in search
    echo "$1" | sed -e 's|[\\.^$(){}+]|\\&|g' -e 's|\[|\\[|g' -e 's|\]|\\]|g'
}

__convert_glob__to_regexp()
{
    # first escape regex special chars, then translate glob to regexp
    __escape_regex_special "$1" | sed -e "s|\*|.*|g" -e "s|?|.|g"
}

regexp_subst()
{
    local expression="$1"
    shift
    sed -i -r -e "$expression" "$@"
}

get_filesize()
{
    if stat -f%z "$1" >/dev/null 2>&1; then
        stat -f%z "$1"
    else
        # coreutils
        stat -c%s "$1"
    fi
}

is_file_greater_2gb() {
    local size
    size=$(get_filesize "$1") || return
    local limit=2147483648
    [ $size -ge $limit ]
}

is_file_greater_4gb() {
    local size
    size=$(get_filesize "$1") || return
    local limit=4294967296
    [ $size -ge $limit ]
}


try_assure_exists()
{
    local package="$2"
    [ -n "$package" ] || package="$(__get_package_for_command "$1")"

    # ask for install: https://bugzilla.altlinux.org/42240
    local ask=''
    [ -n "$non_interactive" ] || ask=1

    ( verbose='' direct='' interactive=$ask epm_assure "$1" $package $3 )
}

assure_exists()
{
    try_assure_exists "$@" || fatal
}


assure_exists_erc()
{
    local package="erc"
    ( direct='' epm_assure "$package" ) || epm ei erc || fatal "erc is not available to install."
}

disabled_eget()
{
    # use internal eget only if exists
    if [ -s $SHAREDIR/tools_eget ] ; then
        ( EGET_BACKEND="$eget_backend" $CMDSHELL "$SHAREDIR"/tools_eget "$@" )
        return
    fi
    fatal "Internal error: missed tools_eget"

    local EGET
    # FIXME: we need disable output here, eget can be used for get output
    assure_exists eget eget 3.3 >/dev/null
    # run external command, not the function
    EGET=$(print_command_path eget) || fatal "Missed command eget from installed package eget"
    $EGET "$@"
}

fetch_url()
{
    local url="$1"
    info 'Fetching $url ...'
    eget -q -O- "$url"
}

sudocmd_eget()
{
    # use internal eget only if exists
    if [ -s $SHAREDIR/tools_eget ] ; then
        sudocmd env EGET_BACKEND="$eget_backend" $CMDSHELL "$SHAREDIR"/tools_eget "$@"
        return
    fi
}

calc_sha256sum()
{
    sha256sum "$1" | awk '{print $1}'
}

get_checksum_value()
{
    echo "$1" | sed 's/^[^:]*://'
}

calc_checksum()
{
    local spec="$1"
    local file="$2"
    case "${spec%%:*}" in
        md5|md5hash)
            md5sum "$file" ;;
        sha1|sha1hash)
            sha1sum "$file" ;;
        sha512|sha512hash)
            sha512sum "$file" ;;
        *)
            sha256sum "$file" ;;
    esac | awk '{print $1}'
}

print_sha256sum()
{
    local checksum=''
    if [ "$1" = "--checksum" ] ; then
        checksum="$2"
        shift 2
        local expected="$(get_checksum_value "$checksum")"
        local pcs="$(calc_checksum "$checksum" "$1")"
        [ "$expected" = "$pcs" ] || fatal "Checksum verification failed (${checksum%%:*}). Awaited: $expected, got: $pcs"
    fi

    local files="$*"
    local i

    local ch_ok=''
    [ -n "$checksum" ] && ch_ok='OK'

    echo "sha256sum:"
    for i in $files ; do
            echo "    $(calc_sha256sum $i) $ch_ok $(basename $i) $(du -Lh $i | cut -f1)"
    done
}

parse_json_value()
{
    local field="$1"
    echo "$field" | grep -q -E "^\[" || field='["'$field'"]'
    epm --inscript --quiet tool json -b | grep -m1 -F "$field" | sed -e 's|.*\][[:space:]]||' | sed -e 's|"\(.*\)"|\1|g'
}

get_json_value()
{
    local src="$1"
    if is_url "$src" ; then
        local toutput
        toutput="$(fetch_url "$src")" || return
        echo "$toutput" | parse_json_value "$2"
    else
        [ -s "$src" ] || fatal 'File $src is missing, can'\''t get JSON'
        parse_json_value "$2" < "$src"
    fi
}

parse_json_values()
{
    local field="$1"
    echo "$field" | grep -q -E "^\[" || field="\[$(echo "$field" | sed 's/[^ ]*/"&"/g' | sed 's/ /,/g'),[0-9]*\]"
    epm --inscript --quiet tool json -b | grep "^$field" | sed -e 's|.*\][[:space:]]||' | sed -e 's|"\(.*\)"|\1|g'
}

parse_json_object_keys()
{
    local field="$1"
    epm --inscript --quiet tool json -b | grep "^\[\"$field\"," | sed -e 's|^\[\"[^\"]*\",\"\([^\"]*\)\"\].*|\1|'
}

get_json_values()
{
    local src="$1"
    if is_url "$src" ; then
        local toutput
        toutput="$(fetch_url "$src")" || return
        echo "$toutput" | parse_json_values "$2"
    else
        [ -s "$src" ] || fatal 'File $src is missing, can'\''t get JSON'
        parse_json_values "$2" < "$src"
    fi
}


__epm_assure_7zip()
{
    # install 7zip in any case (can be used)
    if is_command 7z || is_command 7za || is_command 7zr || is_command 7zz ; then
        :
    else
        # most distros provide 7zip package, including alt p11 and newer, but p10 and older not.
        epm install 7zip || epm install 7-zip || epm install p7zip
    fi
}

disabled_erc()
{

    __epm_assure_7zip

    # use internal eget only if exists
    if [ -s "$SHAREDIR"/tools_erc ] ; then
        $CMDSHELL "$SHAREDIR"/tools_erc "$@"
        return
    fi
    fatal "Internal error: missed tools_erc"

    # FIXME: we need disable output here, ercat can be used for get output
    assure_exists_erc >/dev/null
    # run external command, not the function
    local ERC
    ERC=$(print_command_path erc) || fatal "Missed command erc from installed package erc"
    $ERC "$@"
}

disabled_ercat()
{
    local ERCAT
    # use internal eget only if exists
    if [ -s "$SHAREDIR"/tools_ercat ] ; then
        $CMDSHELL "$SHAREDIR"/tools_ercat "$@"
        return
    fi
    fatal "Internal error: missed tools_ercat"

    # FIXME: we need disable output here, ercat can be used for get output
    assure_exists_erc >/dev/null
    # run external command, not the function
    ERCAT=$(print_command_path ercat) || fatal "Missed command ercat from installed package erc"
    $ERCAT "$@"
}

disabled_estrlist()
{
    if [ -s "$SHAREDIR"/tools_estrlist ] ; then
        $CMDSHELL "$SHAREDIR"/tools_estrlist "$@"
        return
    fi
    fatal "missed tools_estrlist"
}

estrlist()
{
    internal_tools_estrlist "$@"
}

eget()
{
    # check for both
    # we really need that cross here,
    is_command curl || try_assure_exists wget
    is_command wget || try_assure_exists curl
    internal_tools_eget "$@"
}

get_elf_class()
{
    [ -f "$1" ] && [ -r "$1" ] || return 1
    case "$(od -An -tx1 -N5 "$1" 2>/dev/null | tr -d ' \n')" in
        7f454c4601)
            echo 32
            ;;
        7f454c4602)
            echo 64
            ;;
        *)
            return 1
            ;;
    esac
}

is_package_file()
{
    local t
    t="$(get_package_type "$1")" || return 1
    case "$t" in
        ELF|exe|msi|AppImage)
            return 1
            ;;
    esac
    return 0
}

get_package_type()
{
    local i
    local _bn="$(basename "$1")"
    case $_bn in
        *.deb)
            echo "deb"
            return
            ;;
        *.rpm)
            echo "rpm"
            return
            ;;
        *.txz)
            echo "txz"
            return
            ;;
        *.tbz)
            echo "tbz"
            return
            ;;
        *.exe)
            echo "exe"
            return
            ;;
        *.msi)
            echo "msi"
            return
            ;;
        *.AppImage|*.appimage)
            echo "AppImage"
            return
            ;;
        *.pkg.tar.*)
            echo "pkg.tar.$(echo "$_bn" | sed -e 's|.*\.pkg\.tar\.||')"
            return
            ;;
        *)
            if get_elf_class "$1" >/dev/null ; then
                echo "ELF"
                return
            fi
            # print extension by default
            echo "$_bn" | sed -e 's|.*\.||'
            return 1
            ;;
    esac
}


get_help()
{
    if [ "$0" = "/dev/stdin" ] || [ "$0" = "sh" ] ; then
        return
    fi
    local F="$0"
    if [ -n "$2" ] ; then
        is_dirpath "$2" && F="$2" || F="$(dirname $0)/$2"
    fi

    cat "$F" | grep -- "# $1" | while read -r n ; do
        if echo "$n" | grep -q "# $1: PART: " ; then
            echo
            echo "$n" | sed -e "s|# $1: PART: ||"
            continue
        fi
        echo "$n" | grep -q "^ *#" && continue
        opt=`echo $n | sed -e "s|) # $1:.*||g" -e 's|"||g' -e 's@^|@@'`
        desc=`echo $n | sed -e "s|.*) # $1:||g"`
        printf "    %-20s %s\n" "$opt" "$desc"
    done
}

set_bigtmpdir()
{
    # TODO: improve BIGTMPDIR conception
    # https://bugzilla.mozilla.org/show_bug.cgi?id=69938
    # https://refspecs.linuxfoundation.org/FHS_3.0/fhs/ch05s15.html
    # https://geekpeach.net/ru/%D0%BA%D0%B0%D0%BA-systemd-tmpfiles-%D0%BE%D1%87%D0%B8%D1%89%D0%B0%D0%B5%D1%82-tmp-%D0%B8%D0%BB%D0%B8-var-tmp-%D0%B7%D0%B0%D0%BC%D0%B5%D0%BD%D0%B0-tmpwatch-%D0%B2-centos-rhel-7
    if [ -z "$BIGTMPDIR" ] ; then
        BIGTMPDIR="/var/tmp"
        [ -d "$BIGTMPDIR" ] || BIGTMPDIR="$TMPDIR"
    fi
    export BIGTMPDIR
}

assure_tmpdir()
{
    if [ -z "$TMPDIR" ] ; then
        export TMPDIR="/tmp"
        debug "Your have no TMPDIR defined. Using $TMPDIR as fallback."
    fi

    if [ ! -d "$TMPDIR" ] ; then
        fatal "TMPDIR $TMPDIR does not exist."
    fi

    if [ ! -w "$TMPDIR" ] ; then
        fatal "TMPDIR $TMPDIR is not writable."
    fi
}

test_shell()
{
    local R
    R="$($CMDSHELL /dev/null 2>&1)"
    [ -n "$R" ] && fatal "$CMDSHELL is broken (bash wrongly printing out '$R'). Check ~/.bashrc and /etc/bashrc, run $CMDSHELL manually for test."
}


set_distro_info()
{

    test_shell

    # TODO: return when we will not ask run under root
    #[ -n "$SUDO_USER" ] && warning "It is not necessary to run epm using sudo."

    assure_tmpdir

    set_bigtmpdir

    # don't run again in subprocesses
    [ -n "$DISTRVENDOR" ] && return 0

    DISTRVENDOR=internal_distr_info

    # export pack of variables, see epm print info --print-eepm-env
    [ -n "$verbose" ] && $DISTRVENDOR --print-eepm-env
    eval $($DISTRVENDOR --print-eepm-env | grep -v '^ *#')
}

set_pm_type()
{
    local CMD
    set_distro_info

if [ -n "$EPM_BACKEND" ] ; then
    PMTYPE="$EPM_BACKEND"
fi
if [ -n "$FORCEPM" ] ; then
    PMTYPE="$FORCEPM"
fi

case "$PMTYPE" in
    dnf5)
        PMTYPE="dnf5-rpm"
        ;;
esac

case "$PMTYPE" in
    dnf5-rpm)
        DNFCMD="dnf5"
        ;;
    dnf-rpm)
        DNFCMD="dnf"
        ;;
esac

}

is_active_systemd()
{
    [ "$DISTRCONTROL" = "systemd" ]
}

assure_distr()
{
    local distr="$1"
    local TEXT="this option"
    [ -n "$2" ] && TEXT="$2"
    [ "$DISTRNAME" = "$distr" ] || fatal '$TEXT supported only for $distr distro'
}

get_pkg_name_delimiter()
{
   local pkgtype="$1"
   [ -n "$pkgtype" ] || pkgtype="$PKGFORMAT"

   [ "$pkgtype" = "deb" ] && echo "_" && return
   echo "-"
}

__epm_remove_tmp_files()
{
    trap "-" EXIT
    [ -n "$DEBUG" ] && return 0

    [ -n "$verbose" ] && info "Removing tmp files on exit ..."

    if [ -n "$to_clean_tmp_dirs" ] ; then
        echo "$to_clean_tmp_dirs" | while read p ; do
            [ -n "$p" ] || continue
            [ -n "$verbose" ] && echo "rm -rf '$p'"
            rm -rf "$p" 2>/dev/null
        done
    fi

    if [ -n "$to_clean_tmp_files" ] ; then
        echo "$to_clean_tmp_files" | while read p ; do
            [ -n "$p" ] || continue
            rm $verbose -f "$p" 2>/dev/null
        done
    fi

    if [ -n "$to_sudo_clean_tmp_files" ] ; then
        echo "$to_sudo_clean_tmp_files" | while read p ; do
            [ -n "$p" ] || continue
            sudo rm $verbose -f "$p" 2>/dev/null
        done
    fi

    return 0
}


remove_on_exit()
{
    if [ -z "$set_remove_on_exit" ] ; then
        trap "__epm_remove_tmp_files" EXIT
        set_remove_on_exit=1
    fi
    while [ -n "$1" ] ; do
        if [ -d "$1" ] ; then
            to_clean_tmp_dirs="$to_clean_tmp_dirs
$1"
        else
            to_clean_tmp_files="$to_clean_tmp_files
$1"
        fi
        shift
    done
}

sudo_remove_on_exit()
{
    # set trap if needed
    remove_on_exit

    while [ -n "$1" ] ; do
            # don't check, it can be non accessible
            to_sudo_clean_tmp_files="$to_sudo_clean_tmp_files
$1"
        shift
    done
}

has_space()
{
        case "$1" in
            *[[:space:]]*) return 0 ;;
        esac
        return 1
}

filter_glob_list()
{
    local f
    for f in "$@" ; do
        [ -e "$f" ] && printf "%s " "$f"
    done
}


is_url()
{
    echo "$1" | grep -qE "^(file|ftp|http|https|ipfs|rsync):/" && return 0
    # SSH/rsync URL: host:/path or user@host:/path (but not scheme://, not 'rpm file:/path ...')
    echo "$1" | grep -qE '^[^:[:space:]]+:/' && ! echo "$1" | grep -q "://"
}

is_bash()
{
    [ -n "$BASH_VERSION" ]
}

if is_bash ; then
print_command_path()
{
    type -fpP -- "$1" 2>/dev/null
}
else
print_command_path()
{
    command -v "$1" 2>/dev/null
}
fi

is_command()
{
    print_command_path "$1" >/dev/null
}


if ! is_command realpath ; then
realpath()
{
    [ -n "$*" ] || return
    if [ "$1" = "-s" ] ; then
        shift
        echo "$(cd "$(dirname "$1")" && pwd -P)/$(basename "$1")" #"
        return
    fi
    readlink -f "$@"
}
fi



if ! is_command subst ; then
subst()
{
    sed -i -e "$@"
}
fi

__epm_suggest_similar_packages()
{
    local pkg="$1"
    local cache="$epm_vardir/available-packages"
    local count="${suggest_count:-7}"

    # need cache file
    [ -s "$cache" ] || return 1

    # need fzf for fuzzy search
    is_command fzf || return 1

    local similar
    similar="$(fzf -f "$pkg" < "$cache" 2>/dev/null | grep -v "^${pkg}$" | head -$count)"
    [ -z "$similar" ] && return 1

    # Interactive selection if enabled (via config or --interactive flag)
    if [ -n "$suggest_interactive$interactive" ] && inputisatty ; then
        local selected
        selected="$(echo "$similar" | fzf --prompt="$(eval_gettext "Select package"): " --height=10 --reverse)"
        if [ -n "$selected" ] ; then
            echo "$selected"
            return 0
        fi
        return 1
    fi

    # Non-interactive: just show suggestions (to stderr)
    echo "" >&2
    echog "Perhaps you meant:" >&2
    echo "$similar" | sed 's/^/  /' >&2
    return 1
}

__epm_suggest_similar_packages_by_list()
{
    local pkg
    local selected_all=""
    for pkg in "$@" ; do
        local selected
        selected="$(__epm_suggest_similar_packages "$pkg")"
        [ -n "$selected" ] && selected_all="$selected_all $selected"
    done
    echo $selected_all
}

check_core_commands()
{
    #which which >/dev/null || fatal "Can't find which command (which or debianutils package is missed?)"
    is_command grep || fatal "Can't find grep command (coreutils package is missed?)"
    is_command sed || fatal "Can't find sed command (sed package is missed?)"
}

export TEXTDOMAIN=eepm
if [ "$EPMMODE" = "git" ] ; then
    TEXTDOMAINDIR=$PROGDIR/../po
else
    TEXTDOMAINDIR='/usr/share/locale'
fi
export TEXTDOMAINDIR

if [ -d "$TEXTDOMAINDIR" ] && is_command gettext.sh ; then
	. gettext.sh
else
	eval_gettext()
	{
		eval "echo -n \"$@\""
	}
fi

yaml_load_vars()
{
    local file="$1"
    shift
    local data field value
    data="$(epm tool yaml "$file" 2>/dev/null)"
    for field in "$@" ; do
        value="$(printf '%s\n' "$data" | grep "^${field}=" | head -n1 | sed "s/^[^=]*=\"\(.*\)\"$/\1/")"
        # skip if key is not present in yaml (preserve existing value)
        [ -n "$value" ] || continue
        # Use single quotes to prevent command execution in values
        eval "$field='$(printf '%s' "$value" | sed "s/'/'\\\\''/g")'"
    done
}

# File bin/epm-addrepo:


ETERSOFTPUBURL=http://download.etersoft.ru/pub
ALTLINUXPUBURL=http://ftp.altlinux.org/pub/distributions

__epm_addrepo_rhel()
{
    local repo="$*"
    if [ -z "$repo" ] ; then
        message 'Add repo.
                 1. Use with repository URL, f.i. http://www.example.com/example.repo
                 2. Use with epel to add EPEL repository
                 3. Use with powertools to add PowerTools repository
                 4. Use with crb to add Rocky Linux CRB repository'
        return 1
    fi
    case "$1" in
        epel)
            # dnf -y install https://dl.fedoraproject.org/pub/epel/epel-release-latest-8.noarch.rpm
            epm install epel-release
            return 1
            ;;
        powertools)
            # https://serverfault.com/questions/997896/how-to-enable-powertools-repository-in-centos-8
            assure_exists dnf-plugins-core
            sudocmd $DNFCMD config-manager --set-enabled powertools
            return 1
            ;;
        crb)
            # https://wiki.rockylinux.org/rocky/repo/
            assure_exists dnf-plugins-core
            sudocmd $DNFCMD config-manager --set-enabled crb
            return 1
            ;;
    esac
    return 0
}

__get_sign()
{
    local repo="$1"
    rhas "$repo" "^c[0-9]" && echo "[cert8]" && return
    [ "$repo" = "sisyphus" ] && repo="alt"
    # alt c* distr has no alt vendor
    rhas "$DISTRVERSION" "^c[0-9]" && return
    [ -n "$repo" ] && echo "[$repo]"
}

get_archlist()
{
    echo "noarch"
    echo "$DISTRARCH"
    case $DISTRARCH in
        x86_64)
            echo "x86_64-i586"
            ;;
    esac
}

normalize_date()
{
    echo "$1" | sed -e 's|-|/|g' | grep -E "^20[0-3][0-9]/[01][0-9]/[0-3][0-9]$" || fatal "use follow date format: 2017/01/31 or 2017-01-31"
}

__epm_addrepo_add_alt_repo()
{
    local branch="$1"
    local repourl="$2"
    local comp="$3"
    local sign="$4"

    [ -n "$sign" ] || sign="$(__get_sign $branch)"
    [ -n "$comp" ] || comp="classic"

    local i
    for i in $(get_archlist) ; do
        epm repo add "rpm $sign $repourl/$i $comp" || return
    done

}


__epm_addrepo_etersoft_addon()
{
    epm install --skip-installed apt-conf-etersoft-common apt-conf-etersoft-hold || fatal
    # TODO: ignore only error code 22 (skipped) || fatal

    local repo="$1"
    local repopart
    [ "$repo" = "sisyphus" ] && repopart="Sisyphus" || repopart="$repo/branch"

    __epm_addrepo_add_alt_repo "$repo" "$ETERSOFTPUBURL/Etersoft LINUX@Etersoft/$repopart" "addon"
}

__epm_addrepo_main_alt_repo()
{
    local repo="$1"

    local baseurl="http://ftp.basealt.ru/pub/distributions"

    local repopart
    [ "$repo" = "sisyphus" ] && repopart="Sisyphus" || repopart="$repo/branch"

    __epm_addrepo_add_alt_repo "$repo" "$baseurl ALTLinux/$repopart" "classic"
}


__epm_addrepo_altlinux_short()
{
    [ "$1" = "rpm" ] || fatal "only for rpm repo"
    local url="$2"
    local repo="$3"
    local sign="$4"
    local arch

    arch="$(basename "$url")"
    url="$(dirname "$url")"
    docmd epm repo add "rpm ${sign:+$sign }$url $arch $repo"
}


__epm_addrepo_altlinux_url()
{
    local url="$1"
    local sign="$2"
    local arch
    local base
    local repo

    # apt supports 302 redirect only since apt 0.7.21 (14th April 2009)
    url="$(eget --get-real-url $url)"

    # URL to path/RPMS.addon
    base="$(basename "$url")"
    if echo "$base" | grep -q "^RPMS\." ; then
        repo="$(echo $base | sed -e 's|.*\.||')"
        url="$(dirname $url)"
        __epm_addrepo_altlinux_short rpm "$url" "$repo" "$sign"
        return
    fi

    # TODO: add to eget file:/ support and use here
    # URL to path (where RPMS.addon is exists)
    local baseurl="$(eget --list "$url/RPMS.*")"
    base="$(basename "$baseurl")"
    if echo "$base" | grep -q "^RPMS\." ; then
        REPO_NAME="$(echo "$base" | sed -e 's|.*\.||')"
        __epm_addrepo_altlinux_short rpm "$url" "$REPO_NAME" "$sign"
        return
    fi

    # Initial hack for https://altlinux.space/ and forgejo rpm repo
    # https://docs.altlinux.space/alt-repo/
    # apt-repo add rpm https://altlinux.space/api/packages/rirusha/alt/group/libapi-base.repo _arch_ classic
    arch=$DISTRARCH
    REPO_NAME="classic"
    if eget --check-url $url/$arch/base/pkglist.$REPO_NAME ; then
        docmd epm repo add "rpm ${sign:+$sign }$url $arch $REPO_NAME"
        return
    fi

    # URL to {i586,x86_64,noarch}/RPMS.addon
    local res=''
    for arch in $(get_archlist) ; do
        eget --check-url $url/$arch/base/ || continue
        local rd="$(eget --list $url/$arch/RPMS.*)"
        [ -n "$rd" ] || continue
        local REPO_NAME="$(echo "$rd" | sed -e 's|/*$||' -e 's|.*\.||')"
        [ "$REPO_NAME" = "*" ] && continue
        docmd epm repo add "rpm ${sign:+$sign }$url $arch $REPO_NAME"
        res='1'
    done
    [ -n "$res" ] || warning "There is no arch repos in $url"
}


__epm_addrepo_altlinux_help()
{
message '

epm repo add - add branch repo. Use follow params:
    basealt                  - for BaseALT repo
    altsp                    - add ALT SP repo
    yandex                   - for BaseALT repo mirror hosted by Yandex (recommended)
    autoimports              - for BaseALT autoimports repo
    autoports                - for Autoports repo (with packages from Sisyphus rebuilt to the branch)
    altlinuxclub             - for altlinuxclub repo (http://altlinuxclub.ru/)
    deferred                 - Etersoft Sisyphus Deferred stable
    deferred-testing         - Deferred testing (alias: deferred-beta)
    deferred-unstable        - Deferred unstable (alias: deferred-devel)
    deferred.org             - for Etersoft Sisyphus Deferred repo (at mirror.eterfund.org)
    etersoft                 - for LINUX@Etersoft repo
    korinf                   - for Korinf repo
    ximper                   - for Ximper Linux repo
    <task number>            - add task repo
    archive 2018/02/09       - add archive of the repo from that date
    /dir/to/repo [component] - add repo dir generated with epm repo index --init
    URL [arch] [component]   - add repo by URL

Examples:
    # epm repo add yandex
    # epm repo add "rpm http://somesite/pub/product x86_64 addon"
    # epm repo add /var/ftp/pub/altlinux/p10
    # epm repo add --name myrepo "rpm https://example.com x86_64 main"

'
    return
}

__add_line_to_file()
{
    local file="$1"
    local line="$2"
    local sc="sudocmd"
    [ -n "$verbose" ] || sc="sudorun"
    if [ -w "$file" ] || [ ! -e "$file" ] && [ -w "$(dirname "$file")" ] ; then
        sc="command"
    else
        set_sudo
    fi
    # ensure file ends with newline (check last byte)
    [ -s "$file" ] && [ -n "$(tail -c1 "$file")" ] && echo "" | $sc tee -a "$file" >/dev/null
    echo "$line" | $sc tee -a "$file" >/dev/null
}


__epm_addrepo_to_file()
{
    local file="$1"
    shift
    local repo="$*"

    # always skip if repo is already in the list (even with --force)
    epm --quiet repo list "$repo" >/dev/null && return

    if [ -n "$dryrun" ] ; then
        echo "$repo"
        return
    fi

    # try to uncomment in sources.list.d first
    if epm repo enable "^$repo" 2>/dev/null ; then
        return
    fi

    __add_line_to_file "$file" "$repo"

}

__epm_addrepo_alt_dnf_mirror_key()
{
    [ -s "$ALT_DNF_MIRROR_KEYFILE" ] && return
    local tmpfile
    tmpfile=$(mktemp) || fatal
    remove_on_exit $tmpfile
    __alt_assure_downloader
    eget -q -O- "$ALT_DNF_MIRROR_KEYURL" >$tmpfile && [ -s $tmpfile ] || fatal 'Can'\''t download $ALT_DNF_MIRROR_KEYURL'
    assure_exists gpg gnupg2
    a='' gpg --with-colons --with-fingerprint $tmpfile 2>/dev/null | grep -q "^fpr:.*:$ALT_DNF_MIRROR_KEYFPR:" || fatal 'Wrong key in $ALT_DNF_MIRROR_KEYURL (expected fingerprint $ALT_DNF_MIRROR_KEYFPR)'
    chmod 644 $tmpfile
    sudocmd mkdir -p "$(dirname "$ALT_DNF_MIRROR_KEYFILE")"
    sudocmd cp $tmpfile "$ALT_DNF_MIRROR_KEYFILE"
}

__epm_addrepo_dnf_install_file()
{
    local tmpfile="$1"
    local target="$2"

    if [ -n "$dryrun" ] ; then
        echo "# $target"
        cat $tmpfile
        return 1
    fi

    # warn about the same repo ids in other files
    local id f
    for id in $(sed -n 's|^\[\(.*\)\][[:space:]]*$|\1|p' $tmpfile) ; do
        for f in /etc/yum.repos.d/*.repo ; do
            [ "$f" = "$target" ] && continue
            grep -q "^\[$id\]" "$f" 2>/dev/null && warning 'Repo id $id is already used in $f'
        done
    done

    chmod 644 $tmpfile
    sudocmd mkdir -p /etc/yum.repos.d
    sudocmd cp $tmpfile $target
}

__epm_addrepo_dnf_baseurl()
{
    local name="$1"
    local url="$2"
    local gpgcheck="$3"

    local tmpfile
    tmpfile=$(mktemp) || fatal
    remove_on_exit $tmpfile
    cat >$tmpfile <<EOF
[$name]
name=$name
baseurl=$url
enabled=1
gpgcheck=$gpgcheck
EOF
    local target=/etc/yum.repos.d/$name.repo
    __epm_addrepo_dnf_install_file $tmpfile $target || return 0

    if ! sudocmd $DNFCMD makecache --repo=$name ; then
        sudocmd rm -f $target
        fatal 'There is no rpm-md metadata for dnf in $url'
    fi
}

__epm_addrepo_dnf_aptrpm_file()
{
    local name="$1"
    local title="$2"
    local vendor="$3"
    local entries="$4"
    local keyfile="$5"

    local tmpfile
    tmpfile=$(mktemp) || fatal
    remove_on_exit $tmpfile
    local suffix baseurl comp
    while read -r suffix baseurl comp ; do
        [ -n "$comp" ] || continue
        cat >>$tmpfile <<EOF
[$name-$suffix]
name=$title $suffix
type=apt-rpm
baseurl=$baseurl
apt_component=$comp
${vendor:+apt_vendor=$vendor
}${keyfile:+gpgkey=file://$keyfile
}enabled=1

EOF
    done <<EOF
$entries
EOF
    [ -s $tmpfile ] || fatal 'There are no APT-RPM repos for $name'
    local repoids
    repoids="$(sed -n 's|^\[\(.*\)\][[:space:]]*$|\1|p' $tmpfile | tr '\n' ',' | sed -e 's|,$||')"

    local target=/etc/yum.repos.d/$name.repo
    __epm_addrepo_dnf_install_file $tmpfile $target || return 0

    [ -n "$keyfile" ] && __epm_addrepo_alt_dnf_gpgkey "$keyfile"

    # check APT-RPM indexes (base/release is checked by the vendor keys)
    if ! sudocmd $DNFCMD makecache -y --repo=$repoids ; then
        sudocmd rm -f $target
        fatal 'Can'\''t get APT-RPM indexes for $name'
    fi

    # dnf5 on ALT does not import gpgkey from repo file itself
    [ -n "$keyfile" ] && { sudocmd rpm --import "$keyfile" || fatal ; }
    return 0
}

__epm_addrepo_dnf_aptrpm_url_entries()
{
    local url="$1"
    local arch comp
    __alt_dnf_aptrpm_probe_url "$url" | while read -r arch comp ; do
        echo "$arch $url/$arch $comp"
    done
}

__epm_addrepo_dnf_aptrpm_line()
{
    # shellcheck disable=SC2048,SC2086
    set -- $*
    [ "$1" = "rpm" ] || fatal 'Only rpm lines are supported for $PMTYPE on ALT: $*'
    shift
    local vendor=''
    case "$1" in
        \[*\])
            vendor="$(echo "$1" | tr -d '[]')"
            shift
            ;;
    esac
    local url="$1"
    local dist="$2"
    [ -n "$url" ] && [ -n "$dist" ] && [ -n "$3" ] || fatal 'Wrong repo line, use: rpm [vendor] URL DIST component'
    shift 2
    local name comp entries=''
    name="$(echo "$url/$dist" | sed -e 's|^[a-z]*:/*||' -e 's|/*$||' -e 's|[^A-Za-z0-9._-]|_|g')"
    for comp in "$@" ; do
        entries="$entries$comp $url/$dist $comp
"
    done
    __epm_addrepo_dnf_aptrpm_file "$name" "$url $dist" "$vendor" "$entries"
}

__epm_addrepo_dnf_aptrpm_task()
{
    local tn="$1"
    local url archcomps
    url="$(eget --get-real-url "https://git.altlinux.org/tasks/$tn/build/repo")" || fatal 'Can'\''t access task $tn repo'
    url="${url%/}"
    archcomps="$(__epm_addrepo_dnf_aptrpm_url_entries "$url")"
    [ -n "$archcomps" ] || fatal 'There are no arch repos in $url'
    __epm_addrepo_dnf_aptrpm_file "task-$tn" "ALT task $tn" "$(get_task_sign "$tn" | tr -d '[]')" "$archcomps"
}

__epm_addrepo_altlinux_dnf_help()
{
    message '
epm repo add - add repo for $PMTYPE on ALT (to /etc/yum.repos.d).
The type of the added repos is apt-rpm if there are APT-RPM repos (type=apt-rpm) in /etc/yum.repos.d, rpm-md otherwise.
Supported:
    sisyphus, p11, ...       - ALT branch (rpm-md metadata from download.etersoft.ru, APT-RPM from any mirror)
    alt, basealt, etersoft   - current ALT branch
    deferred                 - Etersoft Sisyphus Deferred stable
    deferred-testing         - Deferred testing (alias: deferred-beta)
    deferred-unstable        - Deferred unstable (alias: deferred-devel)
    deferred.org             - Etersoft Sisyphus Deferred repo (at mirror.eterfund.org)
    URL/file.repo            - repo file
    URL or /path/to/repo     - rpm-md repo (f.i. created with epm repo index), or APT-RPM repo URL
    <task number>            - ALT task repo (APT-RPM only)
    rpm [vendor] URL DIST component... - sources.list line (APT-RPM only)
'
}

__epm_addrepo_altlinux_dnf()
{
    if [ -z "$1" ] || [ "$1" = "-h" ] || [ "$1" = "--list" ] || [ "$1" = "--help" ] ; then
        __epm_addrepo_altlinux_dnf_help
        return
    fi

    local repo="$(echo "$1" | tr "[:upper:]" "[:lower:]")"
    case "$repo" in
        sisyphus|p[0-9]*|c[0-9]*|deferred|deferred.org|deferred-*)
            __epm_addrepo_alt_dnf "$repo"
            return
            ;;
        alt|basealt|etersoft)
            __epm_addrepo_alt_dnf "$(echo "$DISTRVERSION" | tr "[:upper:]" "[:lower:]")"
            return
            ;;
    esac

    # sources.list line: rpm [vendor] URL DIST component
    if [ "$1" = "rpm" ] || startwith "$1" "rpm " ; then
        __alt_dnf_uses_aptrpm_repos || fatal 'Repo line $* is supported for $PMTYPE on ALT only with APT-RPM repos (type=apt-rpm in /etc/yum.repos.d)'
        __epm_addrepo_dnf_aptrpm_line "$@"
        return
    fi

    if is_taskarg "$@" ; then
        __alt_dnf_uses_aptrpm_repos || fatal 'Task repos are supported for $PMTYPE on ALT only with APT-RPM repos (type=apt-rpm in /etc/yum.repos.d)'
        local arg
        for arg in "$@" ; do
            is_taskarg "$arg" || continue
            __epm_addrepo_dnf_aptrpm_task "$(get_tasknumber_from_arg "$arg")"
        done
        return
    fi

    local name
    case "$1" in
        *.repo)
            local tmpfile
            tmpfile=$(mktemp) || fatal
            remove_on_exit $tmpfile
            if is_url "$1" ; then
                local url="$1"
                eget -q -O $tmpfile "$url" || fatal 'Can'\''t download $url'
            else
                cp "$1" $tmpfile || fatal
            fi
            __epm_addrepo_dnf_install_file $tmpfile /etc/yum.repos.d/$(basename "$1") || return 0
            return
            ;;
    esac

    if [ -d "$1" ] ; then
        local dir="$(realpath "$1")"
        name="local-$(basename "$dir")"
        __epm_addrepo_dnf_baseurl "$name" "file://$dir" 0
        return
    fi

    if is_url "$1" ; then
        name="$(echo "$1" | sed -e 's|^[a-z]*://||' -e 's|/*$||' -e 's|[^A-Za-z0-9._-]|_|g')"
        # URL with APT-RPM repos ({noarch,x86_64,...}/RPMS.component)
        if __alt_dnf_uses_aptrpm_repos ; then
            local archcomps
            archcomps="$(__epm_addrepo_dnf_aptrpm_url_entries "$1")"
            if [ -n "$archcomps" ] ; then
                __epm_addrepo_dnf_aptrpm_file "$name" "$name" "" "$archcomps"
                return
            fi
        fi
        __epm_addrepo_dnf_baseurl "$name" "$1" 1
        return
    fi

    name="$1"
    fatal 'Repo $name is not supported for $PMTYPE on ALT. Use # epm repo add --help'
}

__epm_addrepo_alt_dnf_repo()
{
    local repo="$1"
    local name="$2"
    local baseurl="$3"
    local keyfile="/etc/pki/rpm-gpg/RPM-GPG-KEY-alt-${4:-$repo}"

    local tmpfile
    tmpfile=$(mktemp) || fatal
    remove_on_exit $tmpfile
    # repomd.xml is signed only on Etersoft mirror
    local repo_gpgcheck=0 mirror_key=''
    case "$baseurl" in
        $ALT_DNF_MIRROR/*)
            repo_gpgcheck=1
            mirror_key=" file://$ALT_DNF_MIRROR_KEYFILE"
            ;;
    esac
    local i repoids=''
    for i in $(__alt_dnf_archlist) ; do
        repoids="$repoids${repoids:+,}$repo-$i"
        cat >>$tmpfile <<EOF
[$repo-$i]
name=$name $i
baseurl=$baseurl/$i
enabled=1
gpgcheck=1
repo_gpgcheck=$repo_gpgcheck
gpgkey=file://$keyfile$mirror_key

EOF
    done
    local target=/etc/yum.repos.d/alt-$repo.repo
    __epm_addrepo_dnf_install_file $tmpfile $target || return 0

    __epm_addrepo_alt_dnf_gpgkey "$keyfile"
    [ "$repo_gpgcheck" = "1" ] && __epm_addrepo_alt_dnf_mirror_key

    # check rpm-md metadata via dnf itself (it is generated only on download.etersoft.ru mirror)
    # -y: import the keys (the mirror key fingerprint is checked above)
    if ! sudocmd $DNFCMD makecache -y --repo=$repoids ; then
        sudocmd rm -f $target
        fatal 'There is no rpm-md metadata for dnf in $baseurl'
    fi

    # dnf5 on ALT does not import gpgkey from repo file itself
    sudocmd rpm --import "$keyfile" || fatal
}

__epm_addrepo_alt_dnf()
{
    local repo="$1"
    local baseurl aptrpm=''
    __alt_dnf_uses_aptrpm_repos && aptrpm=1
    if [ -n "$aptrpm" ] ; then
        baseurl="$(__alt_dnf_aptrpm_baseurl "$repo")" || fatal 'Unsupported ALT repo $repo for $PMTYPE'
    else
        baseurl="$(__alt_dnf_baseurl "$repo")" || fatal 'Unsupported ALT repo $repo for $PMTYPE'
    fi

    local name
    local keyname="sisyphus"
    case "$repo" in
        sisyphus)
            name="ALT Sisyphus"
            ;;
        deferred*)
            [ "$DISTRVERSION" = "Sisyphus" ] || fatal "Etersoft Sisyphus Deferred supported only for ALT Sisyphus based systems."
            repo="$(__alt_deferred_dnf_id "${baseurl##*/}")" || fatal
            case "${baseurl##*/}" in
                Deferred) name="Etersoft Sisyphus Deferred stable" ;;
                Deferred_BETA) name="Etersoft Sisyphus Deferred testing" ;;
                Deferred_DEVEL) name="Etersoft Sisyphus Deferred unstable" ;;
            esac
            ;;
        *)
            name="ALT $repo"
            keyname="$repo"
            ;;
    esac

    if [ -n "$aptrpm" ] ; then
        local arch archcomps=''
        for arch in $(__alt_dnf_archlist) ; do
            archcomps="$archcomps$arch $baseurl/$arch classic
"
        done
        # the vendor key of a branch does not sign old packages: check them by all ALT keys
        __epm_addrepo_dnf_aptrpm_file "alt-$repo" "$name" "$(__alt_dnf_aptrpm_vendor "$repo")" "$archcomps" "/etc/pki/rpm-gpg/RPM-GPG-KEY-alt-$keyname"
        return
    fi

    __epm_addrepo_alt_dnf_repo "$repo" "$name" "$baseurl" "$keyname"
}

__epm_addrepo_altlinux()
{
    local repo="$*"

    if [ -z "$repo" ] || [ "$repo" = "-h" ] || [ "$repo" = "--list" ] || [ "$repo" = "--help" ] ; then
        __epm_addrepo_altlinux_help
        return
    fi

    # 'rpm protocol:/path/to/repo/arch component' (no sign, arch in the URL)
    if [ "$1" = "rpm" ] && is_url "$2" && [ -n "$3" ] && [ -z "$4" ] ; then
        __epm_addrepo_altlinux_short "$@"
        return
    fi

    # /path/to/repo
    if [ -d "$1" ] ; then
        __epm_addrepo_altlinux_url "file:$1"
        return
    fi

    # file:/path/to/repo or http://path/to/repo
    if is_url "$1" ; then
        __epm_addrepo_altlinux_url "$1"
        return
    fi

    local branch="$(echo "$DISTRVERSION" | tr "[:upper:]" "[:lower:]")"
    [ -n "$branch" ] || fatal "Empty DISTRVERSION"

    case "$1" in
        etersoft)
            # TODO: return when Etersoft improved its repos
            #info "add Etersoft's addon repo"
            #__epm_addrepo_etersoft_addon $branch
            epm repo add $branch
            epm repo change etersoft
            return 0
            ;;
        basealt|alt|altsp)
            repo="$branch"
            ;;
        yandex)
            epm repo add $branch
            epm repo change yandex
            return 0
            ;;
        autoimports)
            repo="autoimports.$branch"
            ;;
        autoports)
            local http="http"
            epm installed apt-https && http="https"
            case $branch in
                p10|p9|p8)
                    ;;
                *)
                    fatal "Autoports is not supported for $DISTRNAME $branch. Check https://www.altlinux.org/Autoports ."
                    ;;
            esac
            epm repo addkey cronbuild "DE73F3444C163CCD751AC483B584C633278EB305" "Cronbuild Service <cronbuild@altlinux.org>"
            for i in $DISTRARCH noarch ; do
                epm repo add "rpm [cronbuild] $http://autoports.altlinux.org/pub ALTLinux/autoports/$branch/$i autoports"
            done
            return 0
            ;;
        altlinuxclub)
            repo="altlinuxclub.$branch"
            ;;
        autoimports.*|altlinuxclub.*)
            repo="$1"
            ;;
        korinf)
            local http="http"
            epm installed apt-https && http="https"
            epm repo add "rpm $http://download.etersoft.ru/pub Korinf/$DISTRARCH/$DISTRNAME/$DISTRVERSION main"
            return 0
            ;;
        ximper|ximperlinux)
            [ "$DISTRVERSION" = "Sisyphus" ] || fatal "Ximper Linux repo is applicable to Sisyphus only"
            epm install --scripts "https://download.etersoft.ru/pub/Etersoft/XimperLinux/Current/Additives/$DISTRARCH/RPMS.addon/ximper-repos-[0-9]*.$DISTRARCH.rpm"
            return 0
            ;;
        deferred|Deferred|deferred-*)
            local dir
            dir="$(__alt_deferred_dir "$1")" || fatal 'Unknown Deferred channel: $1'
            [ "$dir" = Deferred ] || [ "$DISTRVERSION" = Sisyphus ] || fatal "Etersoft Sisyphus Deferred supported only for ALT Sisyphus based systems."
            __epm_addrepo_add_alt_repo sisyphus "https://download.etersoft.ru/pub Etersoft/Sisyphus/$dir" classic
            return
            ;;
        deferred.org)
            [ "$DISTRVERSION" = "Sisyphus" ] || fatal "Etersoft Sisyphus Deferred supported only for ALT Sisyphus based systems."
            __epm_addrepo_add_alt_repo "$branch" "http://mirror.eterfund.org/pub Etersoft/Sisyphus/Deferred" "classic"
            return 0
            ;;
        archive)
            if [ "$2" = "sisyphus" ] ; then
                branch="$2"
                shift
            fi
            datestr="$(normalize_date $2)"
    
            __epm_addrepo_add_alt_repo "$branch" "$ALTLINUXPUBURL archive/$branch/date/$datestr" "classic"

            return 0
            ;;
        deffered)
            warning "Did you mean 'deferred'?"
            return 1
            ;;
    esac

    if is_taskarg "$@" ; then
        local arg tn
        for arg in "$@" ; do
            is_taskarg "$arg" || continue
            tn=$(get_tasknumber_from_arg "$arg")
            __epm_addrepo_altlinux_url "https://git.altlinux.org/tasks/$tn/build/repo" "$(get_task_sign "$tn")"
        done
        return
    fi

    case "$repo" in
        c10f*|c9f*|c9)
            __epm_addrepo_main_alt_repo "$repo"
            return
            ;;
        p11|p10|p9|p8)
            __epm_addrepo_main_alt_repo "$repo"
            return
            ;;
        sisyphus|Sisyphus)
            __epm_addrepo_main_alt_repo "$(echo $repo | tr "[:upper:]" "[:lower:]")"
            return
            ;;
    esac

    if echo "$repo" | grep -q "https://" ; then
        local mh="$(echo /usr/lib*/apt/methods/https)"
        assure_exists $mh apt-https
    fi

    # when add correct sources.list string
    if echo "$repo" | grep -q "^rpm " ; then
        __epm_addrepo_to_file $APT_SOURCES_LIST "$repo"
        return
    fi

    # TODO: rewrite this fallback
    assure_exists apt-repo
    sudocmd apt-repo $dryrun add "$repo"
}


__epm_addrepo_astra()
{
    local repo="$*"
    local distrname="$1"

    if [ -z "$repo" ] || [ "$repo" = "--help" ]; then
        message 'Add repo. You can use follow params:
                    distribution component name
                    full sources list line
                    URL version component'
        return
    fi

    local reponame="$(epm print info --repo-name)"

    # allow version shortcuts: epm repo set 1.7 / epm repo set 1.8
    case "$distrname" in
        1.7|1.8)
            reponame="${distrname}_x86-64"
            distrname="astra"
            ;;
        astra)
            ;;
    esac

    # keywords
    # https://wiki.astralinux.ru/pages/viewpage.action?pageId=3276859
    case "$distrname-$reponame" in
        astra-1.7_x86-64)
            # TODO epm repo change http / https
            epm install --skip-installed apt-transport-https ca-certificates || fatal
            if epm repo list "dl.astralinux.ru/astra/stable/1.7_x86-64" ; then
                fatal "Astra repo is already in the list"
            fi
            # https://wiki.astralinux.ru/pages/viewpage.action?pageId=158598882
            epm repo add "deb [arch-=i386] https://dl.astralinux.ru/astra/stable/1.7_x86-64/repository-main/     1.7_x86-64 main contrib non-free"
            epm repo add "deb [arch-=i386] https://dl.astralinux.ru/astra/stable/1.7_x86-64/repository-update/   1.7_x86-64 main contrib non-free"
            epm repo add "deb [arch-=i386] https://dl.astralinux.ru/astra/stable/1.7_x86-64/repository-base/     1.7_x86-64 main contrib non-free"
            epm repo add "deb [arch-=i386] https://dl.astralinux.ru/astra/stable/1.7_x86-64/repository-extended/ 1.7_x86-64 main contrib non-free"
            epm repo add "deb [arch-=i386] https://dl.astralinux.ru/astra/stable/1.7_x86-64/repository-extended/ 1.7_x86-64 astra-ce"
            return
            ;;
        astra-1.8_x86-64)
            # TODO epm repo change http / https
            epm install --skip-installed apt-transport-https ca-certificates || fatal
            if epm repo list "dl.astralinux.ru/astra/stable/$reponame" ; then
                fatal "Astra repo is already in the list"
            fi
            epm repo add "deb [arch-=i386] https://dl.astralinux.ru/astra/stable/$reponame/main-repository/     $reponame main contrib non-free non-free-firmware"
            epm repo add "deb [arch-=i386] https://dl.astralinux.ru/astra/stable/$reponame/extended-repository/ $reponame main contrib non-free non-free-firmware"
            return
            ;;
        astra-orel)
            # TODO epm repo change http / https
            epm install --skip-installed apt-transport-https ca-certificates || fatal
            # https://wiki.astralinux.ru/pages/viewpage.action?pageId=158605543
            epm repo add "deb [arch=amd64] https://dl.astralinux.ru/astra/frozen/$(epm print info -v)_x86-64/$(epm print info --full-version)/repository stable main contrib non-free"
            #epm repo add "deb https://download.astralinux.ru/astra/stable/orel/repository/ orel main contrib non-free"
            return
            ;;
        astra-*)
            fatal 'Unsupported distro version $distrname-$reponame, see # epm print info output.'
            ;;
    esac

    __epm_addrepo_to_file $APT_SOURCES_LIST "$repo"
    return
}

__epm_addrepo_alpine()
{
    local repo="$1"
    is_url "$repo" || fatal "Only URL is supported"
    __epm_addrepo_to_file /etc/apk/repositories "$repo"
}

__epm_addrepo_deb()
{
    assure_exists apt-add-repository software-properties-common
    local ad="$DISTRARCH"
    # TODO: move to distro_info
    local nd="$(a= lsb_release -cs)"
    local repo="$*"

    if [ -z "$repo" ] || [ "$repo" = "--help" ]; then
        message 'Add repo. You can use follow params:
                  docker - add official docker repo
                  ppa:<user>/<ppa-name> - add PPA repo
                  distribution component name
                  full sources list line
                  URL version component'
        return
    fi

    # keywords
    case "$1" in
        docker)
            __epm_addkey_deb https://download.docker.com/linux/$PKGVENDOR/gpg "9DC858229FC7DD38854AE2D88D81803C0EBFCD88"
            repo="https://download.docker.com/linux/$PKGVENDOR $nd stable"
            ;;
    esac

    # if started from url, use heroistic
    if echo "$repo" | grep -E -q "^https?://" ; then
        repo="deb [arch=$ad] $repo"
    fi

    if echo "$repo" | grep -q "https://" ; then
        assure_exists /usr/share/doc/apt-transport-https apt-transport-https
        assure_exists /usr/sbin/update-ca-certificates ca-certificates 
    fi

    if [ -d "$repo" ] ; then
        epm repo add "deb file:$repo ./"
        return
    fi

    if is_command apt-add-repository ; then
        # FIXME: quotes in showcmd/sudocmd
        showcmd apt-add-repository "$repo"
        sudorun apt-add-repository "$repo"
        info "Check file $APT_SOURCES_LIST if needed"
        return
    else
        warning "apt-add-repository is not installed, use file $APT_SOURCES_LIST directly"
        __epm_addrepo_to_file $APT_SOURCES_LIST "$repo"
    fi  

}

epm_addrepo_help()
{
    message 'epm addrepo - add package repository
Usage: epm addrepo [options] <repo>

Options:'
    get_help HELPOPT $SHAREDIR/epm-addrepo
    message '
Examples:
  epm repo add yandex
  epm repo add "rpm http://somesite/pub/product x86_64 addon"
  epm repo add --name akvis "rpm https://akvis-alt.sfo2.cdn.digitaloceanspaces.com x86_64 akvis"
  epm repo add --disabled --name angie "rpm [angie] https://download.angie.software/angie/altlinux/11/ x86_64 main"

With --name, the repo is stored in sources.list.d/<name>.list.
With --disabled, the repo line is commented out.
Use repo/package install syntax to install from named repos:
  epm install akvis/alivecolors
  epm install angie/angie
'
}

__get_repo_filename()
{
    local repo="$*"

    # Try to extract [name] from repo string: "rpm [name] URL arch comp"
    local bracket_name="$(echo "$repo" | sed -n 's/.*\[\([^]]*\)\].*/\1/p')"
    if [ -n "$bracket_name" ] ; then
        echo "$bracket_name"
        return
    fi

    # Use last component: "rpm URL arch component" -> "component"
    local last="$(echo "$repo" | sed -e 's/[[:space:]]*$//' | awk '{print $NF}')"
    # For deb repos: "deb URL suite component" -> last word
    if [ -n "$last" ] && [ "$last" != "rpm" ] && [ "$last" != "deb" ] ; then
        echo "$last"
        return
    fi

    # Fallback: extract domain from URL
    echo "$repo" | grep -o 'https\?://[^/[:space:]]*' | head -1 | sed -e 's|.*://||' -e 's|\..*||'
}

epm_addrepo()
{
local disabled=
local repo_name=

while true ; do
    case "$1" in
        -h|--help)           # HELPOPT: print this help
            epm_addrepo_help
            return
            ;;
        --disabled)          # HELPOPT: add repo as disabled (commented out) in sources.list.d
            disabled=1
            shift
            ;;
        --name)              # HELPOPT: save repo to sources.list.d/<name>.list (enables repo/package install syntax)
            shift
            repo_name="$1"
            shift
            ;;
        --name=*)            # HELPOPT: save repo to sources.list.d/<name>.list (--name=reponame)
            repo_name="$(echo "$1" | sed -e 's|--name=||')"
            shift
            ;;
        *)
            break
            ;;
    esac
done

local repo="$*"

if [ -n "$repo_name" ] ; then
    if [ -z "$repo" ] ; then
        fatal '--name requires a repo string'
    fi

    case $PMTYPE in
        apt-rpm|apt-dpkg)
            ;;
        *)
            fatal '--name is only supported for apt-based systems'
            ;;
    esac

    local file="$APT_SOURCES_LIST_D/$repo_name.list"
    local line="$repo"
    [ -n "$disabled" ] && line="# $repo"

    # check for duplicate (both enabled and disabled forms)
    if [ -s "$file" ] && grep -q -F "$repo" "$file" ; then
        info "Repo '$repo_name' already contains this source"
        return
    fi

    # also check if repo already exists in other sources (including disabled)
    if epm --quiet repo list --all "$repo" >/dev/null 2>&1 ; then
        info "Repo is already in the sources list"
        return
    fi

    if [ -n "$dryrun" ] ; then
        echo "$line -> $file"
        return
    fi

    __add_line_to_file "$file" "$line"
    [ -n "$disabled" ] && info "Added disabled repo to $file" || info "Added repo to $file"
    return
fi

case "$1" in
    copr/*)
        local owner_project="$(echo "$1" | sed 's|^copr/||')"
        case $PMTYPE in
            dnf-rpm)
                assure_exists dnf-plugins-core
                sudocmd $DNFCMD copr enable -y "$owner_project"
                ;;
            dnf5-rpm)
                sudocmd $DNFCMD copr enable -y "$owner_project"
                ;;
            yum-rpm)
                assure_exists yum-plugin-copr
                sudocmd yum copr enable -y "$owner_project"
                ;;
            *)
                fatal "Copr repos are only supported on Fedora/RHEL systems (dnf/yum)"
                ;;
        esac
        return
        ;;
esac

case $PMTYPE in
    stplr)
        sudocmd stplr repo add "$@"
        return
        ;;
esac

case $BASEDISTRNAME in
    "alt")
        if [ "$PMTYPE" = "apt-rpm" ] || __alt_dnf_uses_apt_sources ; then
            __epm_addrepo_altlinux "$@"
            return
        fi
        if [ "$PMTYPE" = "dnf-rpm" ] || [ "$PMTYPE" = "dnf5-rpm" ] ; then
            __epm_addrepo_altlinux_dnf "$@"
            return
        fi
        ;;
    "astra")
        __epm_addrepo_astra "$@"
        return
        ;;
    "apk")
        __epm_addrepo_alpine "$repo" || return
        ;;
esac

case $PMTYPE in
    apt-dpkg)
        __epm_addrepo_deb "$@"
        ;;
    aptitude-dpkg)
        info "You need manually add repo to $APT_SOURCES_LIST (TODO)"
        ;;
    yum-rpm)
        assure_exists yum-utils
        __epm_addrepo_rhel "$repo" || return
        sudocmd yum-config-manager --add-repo "$repo"
        ;;
    dnf-rpm)
        __epm_addrepo_rhel "$repo" || return
        sudocmd $DNFCMD config-manager --add-repo "$repo"
        ;;
    dnf5-rpm)
        __epm_addrepo_rhel "$repo" || return
        sudocmd $DNFCMD config-manager addrepo --from-repofile "$repo"
        ;;
    urpm-rpm)
        sudocmd urpmi.addmedia "$@"
        ;;
    zypper-rpm)
        sudocmd zypper ar "$repo"
        ;;
    emerge)
        sudocmd layman -a "$repo"
        ;;
    pacman)
        info "You need manually add repo to /etc/pacman.conf"
        # Only for alone packages:
        #sudocmd repo-add $pkg_filenames
        ;;
    pisi)
        sudocmd pisi add-repo "$repo"
        ;;
    npackd)
        sudocmd npackdcl add-repo --url="$repo"
        ;;
    winget)
        sudocmd winget source add "$repo"
        ;;
    nix)
        sudocmd nix-channel --add "$repo"
        ;;
    termux-pkg)
        sudocmd pkg install "$repo"
        ;;
    slackpkg)
        info "You need manually add repo to /etc/slackpkg/mirrors"
        ;;
    *)
        fatal 'Have no suitable command for $PMTYPE in epm_addrepo()'
        ;;
esac

}

# File bin/epm-assure:

__check_command_in_path()
{
    # with hack for sudo case
    ( PATH=$PATH:/sbin:/usr/sbin print_command_path "$1" )
}

__epm_need_update()
{
    local PACKAGE="$1"
    local PACKAGEVERSION="$2"

    [ -n "$PACKAGEVERSION" ] || return 0

    is_installed "$PACKAGE" || return 0

    # epm print version for package N
    local INSTALLEDVERSION=$(query_package_field "version" "$PACKAGE")
    # if needed >= installed, return 0
    [ "$(compare_version "$PACKAGEVERSION" "$INSTALLEDVERSION")" -gt 0 ] && return 0

    return 1
}

__epm_assure_checking()
{
    local CMD="$1"
    local PACKAGE="$2"
    local PACKAGEVERSION="$3"

    [ -n "$PACKAGEVERSION" ] && return 1

    if is_dirpath "$CMD" ; then
        # TODO: check for /usr/bin, /bin, /usr/sbin, /sbin
        if [ -e "$CMD" ] ; then
            if [ -n "$verbose" ] ; then
                info 'File or directory $CMD is already exists.'
                epm qf "$CMD" >&2
            fi
            return 0
        fi

        [ -n "$PACKAGE" ] || fatal "You need run with package name param when use with absolute path to non executable file"
        return 1
    fi

    if __check_command_in_path "$CMD" >/dev/null ; then
        if [ -n "$verbose" ] ; then
            local compath="$(__check_command_in_path "$1")"
            info 'Command $CMD is exists: $compath'
            epm qf "$compath" >&2
        fi
        return 0
    fi

    # at least check if the package is installed
    is_installed "$PACKAGE" && return 0

    return 1
}



epm_assure()
{
    local CMD="$1"
    local PACKAGE="$2"
    local PACKAGEVERSION="$3"
    [ -n "$PACKAGE" ] || PACKAGE="$1"

    __epm_assure_checking $CMD $PACKAGE $PACKAGEVERSION && return 0

    __epm_need_update $PACKAGE $PACKAGEVERSION || return 0

    # dnf on ALT has no repos by default (they are in apt sources.list)
    case $PMTYPE in
        dnf-rpm|dnf5-rpm)
            if [ "$BASEDISTRNAME" = "alt" ] && ! ls /etc/yum.repos.d/*.repo >/dev/null 2>&1 ; then
                warning 'There are no repos for $PMTYPE to install $PACKAGE. Run # epm repo set sisyphus first.'
                return 1
            fi
            ;;
    esac

    info 'Installing appropriate package for $CMD command...'
    # can't be used in epm ei case
    #docmd epm --auto install $PACKAGE || return
    if ! (repack='' pkg_names="$PACKAGE" pkg_files='' pkg_urls='' epm_install ) ; then
        # Try AUR for Arch Linux
        if [ "$PMTYPE" = "pacman" ] ; then
            (repack='' pkg_names="aur/$PACKAGE" pkg_files='' pkg_urls='' epm_install ) || return
        else
            return 1
        fi
    fi

    # keep auto installed packages
    # https://bugzilla.altlinux.org/42240
    #load_helper epm-mark
    #epm_mark_auto "$PACKAGE"

    # no check if we don't need a version
    [ -n "$PACKAGEVERSION" ] || return 0

    # check if we couldn't update and still need update
    __epm_need_update $PACKAGE $PACKAGEVERSION || return 0

    local textpackage
    [ -n "$PACKAGEVERSION" ] && textpackage=" >= $PACKAGEVERSION"
    warning 'Can'\''t assure in $CMD command from $PACKAGE$textpackage package'
    return 1
}

# File bin/epm-audit:

epm_audit()
{

[ -z "$pkg_filenames" ] || fatal "No arguments are allowed here"

case $PMTYPE in
    pkgng)
        sudocmd pkg audit -F
        ;;
    apk)
        sudocmd apk audit
        ;;
    *)
        fatal 'Have no suitable command for $PMTYPE in epm_audit()'
        ;;
esac

}

# File bin/epm-autoorphans:

__epm_orphan_altrpm()
{
    if [ "$PMTYPE" != "apt-rpm" ] ; then
        docmd $DNFCMD -q repoquery --qf '%{name}\n' --extras
        return
    fi
    set_aptcache
    docmd $APTCACHE list-extras
}

epm_autoorphans()
{

[ -z "$*" ] || fatal "No arguments are allowed here"

case $BASEDISTRNAME in
    alt)
        # ALT Linux only
        [ "$PMTYPE" = "apt-rpm" ] && assure_exists /usr/share/apt/scripts/list-extras.lua apt-scripts
        if [ -z "$dryrun" ] ; then
            message "We will try remove all installed packages which are missed in repositories"
            warning "Use with caution!"
        fi
        epm Upgrade || fatal
        info "Retrieving orphaned packages list ..."
        local PKGLIST=$(__epm_orphan_altrpm \
            | sed -e "s/\.32bit//g" \
            | grep -v -- "^eepm$" \
            | grep -v -- "^distro_info$" \
            | grep -v -- "^kernel")

        # TODO: implement for other PMTYPE
        info "Retrieving packages installed via epm play ..."
        local play_installed="$(epm play --list-installed-packages)"
        if [ -n "$play_installed" ] ; then
            message "Skip follow packages installed via epm play:" $(echo $play_installed | xargs -n1000 echo)
            PKGLIST="$(estrlist exclude "$play_installed" "$PKGLIST")"
        fi

        # TODO: implement for other PMTYPE
        local hold_packages="$(epm mark --short showhold)"
        if [ -n "$hold_packages" ] ; then
            message "Skip follow packages on hold:" $(echo $hold_packages | xargs -n1000 echo)
            PKGLIST="$(estrlist exclude "$hold_packages" "$PKGLIST")"
        fi

        if [ -n "$PKGLIST" ] ; then
            if [ -z "$dryrun" ] ; then
                showcmd epm remove $dryrun $force $PKGLIST
                confirm_info "We will remove packages above."
            fi
            info
            info
            docmd epm remove $dryrun $force $(subst_option non_interactive --auto) $PKGLIST
        else
            message "There are no orphan packages in the system."
        fi
        return 0
        ;;
esac

case $PMTYPE in
    apt-dpkg|aptitude-dpkg)
        assure_exists deborphan
        showcmd deborphan
        a='' deborphan | docmd epm remove $dryrun
        ;;
    #aura)
    #    sudocmd aura -Oj
    #    ;;
    yum-rpm)
        docmd epm upgrade
        assure_exists package-cleanup yum-utils
        showcmd package-cleanup --orphans
        local PKGLIST=$(a= package-cleanup -q --orphans | grep -v "^eepm-")
        docmd epm remove $dryrun $PKGLIST
        ;;
    dnf-rpm|dnf5-rpm)
        # TODO: dnf list extras
        docmd epm upgrade
        assure_exists package-cleanup dnf-utils
        showcmd package-cleanup --orphans
        local PKGLIST=$(a= package-cleanup -q --orphans | grep -v "^eepm-")
        docmd epm remove $dryrun $PKGLIST
        ;;
    urpm-rpm)
        if [ -n "$dryrun" ] ; then
            fatal "--dry-run is not supported yet"
        else
            showcmd urpme --report-orphans
            sudocmd urpme --auto-orphans
        fi
        ;;
    #emerge)
    #    sudocmd emerge --depclean
    #    assure_exists revdep-rebuild
    #    sudocmd revdep-rebuild
    #    ;;
    pacman)
        if [ -n "$dryrun" ] ; then
            info "Autoorphans packages list:"
            sudocmd pacman -Qdtq
        else
            sudocmd pacman -Qdtq | sudocmd pacman -Rs -
        fi
        ;;
    slackpkg)
        # clean-system removes non official packages
        sudocmd slackpkg clean-system
        ;;
    eopkg)
        sudocmd eopkg remove-orphans
        ;;
    pisi)
        sudocmd pisi remove-orphaned
        ;;
    #guix)
    #    sudocmd guix gc
    #    ;;
    #pkgng)
    #    sudocmd pkg autoremove
    #    ;;
    zypper-rpm)
        # https://www.linux.org.ru/forum/desktop/11931830
        assure_exists zypper zypper 1.9.2
        # For zypper < 1.9.2: zypper se -si | grep 'System Packages'
        sudocmd zypper packages --orphaned
        # FIXME: x86_64/i586 are duplicated
        local PKGLIST=$(a= zypper packages --orphaned | tail -n +5 | cut -d \| -f 3 | sort -u)
        docmd epm remove $dryrun --clean-deps $PKGLIST
        ;;
    xbps)
        if [ -n "$dryrun" ] ; then
            fatal "--dry-run is not supported yet"
        else
            sudocmd xbps-remove -o
        fi
        ;;
    *)
        fatal 'Have no suitable command for $PMTYPE in epm_autoorphans()'
        ;;
esac

}

# File bin/epm-autoremove:


__epm_print_excluded()
{
    local pkgs="$1"
    local fullpkgs="$2"
    local excluded
    excluded="$(estrlist exclude "$pkgs" "$fullpkgs")"
    if [ -n "$excluded" ] ; then
        message "Skipped manually installed:"
        estrlist union $excluded
    fi
}

__epm_autoremove_altrpm_pp()
{
    local pkgs fullpkgs

    info "Removing unused python/perl modules..."

    local libexclude="$1"

    local flag=

    set_aptcache
    showcmd "$APTCACHE list-nodeps | grep -E -- \"$libexclude\""
    fullpkgs=$(a= $APTCACHE list-nodeps | grep -E -- "$libexclude" )
    pkgs=$(skip_manually_installed $fullpkgs)

    if [ -n "$dryrun" ] ; then
        info "Packages for autoremoving:"
        echo "$pkgs"
        __epm_print_excluded "$pkgs" "$fullpkgs"
        return 0
    fi

    if [ -n "$pkgs" ] ; then
        info "The command we will run:"
        showcmd rpm -v -e $pkgs
        __epm_print_excluded "$pkgs" "$fullpkgs"

        confirm_info "We will remove unused (without dependencies) packages above."

        sudocmd rpm -v -e $pkgs && flag=1
    fi


    if [ -n "$flag" ] ; then
        info
        info "call again for next cycle until all modules will be removed"
        __epm_autoremove_altrpm_pp "$libexclude"
    fi

    return 0
}

__epm_autoremove_altrpm_package_group()
{
    if epmqp "$*" ; then
        confirm_info "We will remove unused (without dependencies) packages above."
        docmd epm remove $(epmqp --short "$*")
    fi
}

__epm_autoremove_altrpm_lib()
{
    local pkgs fullpkgs

    local flag=''
    local opt="$1"
    local libgrep=''
    info
    case "$opt" in
        libs)
            info "Removing all non -devel/-debuginfo libs packages not need by anything..."
            local develrule='-(devel|devel-static)$'
            libgrep='^(lib|bzlib|zlib)'
            ;;
        i586-libs)
            info "Removing all non -devel/-debuginfo i586-libs packages not need by anything..."
            local develrule='-(devel|devel-static)$'
            libgrep='^(i586-lib|i586-bzlib|i586-zlib)'
            ;;
        devel)
            info "Removing all non -debuginfo libs packages (-devel too) not need by anything..."
            local develrule='-(NONONO)$'
            libgrep='^(lib|bzlib|zlib)'
            ;;
        *)
            fatal "Internal error: unsupported opt $opt"
    esac

    # https://www.altlinux.org/APT_в_ALT_Linux/Советы_по_использованию#apt-cache_list-nodeps
    set_aptcache
    showcmd "$APTCACHE list-nodeps | grep -E -- \"$libgrep\""
    fullpkgs=$(a= $APTCACHE list-nodeps | grep -E -- "$libgrep" \
        | sed -e "s/[-\.]32bit$//g" \
        | grep -E -v -- "$develrule" \
        | grep -E -v -- "-(debuginfo)$" \
        | grep -E -v -- "-(util|utils|tool|tools|plugin|daemon|help)$" \
        | grep -E -v -- "^(libva-|libvdpau-va-gl)$" \
        | grep -E -v -- "^(libsystemd|libreoffice|libnss|libvirt-client|libvirt-daemon|libsasl2-plugin|eepm|distro_info)" )
    pkgs=$(skip_manually_installed $fullpkgs)

    if [ -n "$dryrun" ] ; then
        info "Packages for autoremoving:"
        echo "$pkgs"
        __epm_print_excluded "$pkgs" "$fullpkgs"
        return 0
    fi

    if [ -n "$pkgs" ] ; then
        info "The command we will run:"
        showcmd rpm -v -e $pkgs
        __epm_print_excluded "$pkgs" "$fullpkgs"
        confirm_info "We will remove unused (without dependencies) packages above."

        sudocmd rpm -v -e $pkgs && flag=1
    fi

    if [ -n "$flag" ] ; then
        info
        info "call again for next cycle until all libs will be removed"
        __epm_autoremove_altrpm_lib $opt
    fi

    return 0
}


epm_autoremove_default_groups="python2 python3 perl gem ruby libs"

__epm_autoremove_altrpm()
{
    local i
    assure_exists /usr/share/apt/scripts/list-nodeps.lua apt-scripts

    if [ -z "$*" ] ; then
        pkg_names="$epm_autoremove_default_groups"
    elif [ "$*" = "python" ] ; then
        pkg_names="python2 python3"
    fi

    for i in "$@" ; do
        case $i in
        libs)
            __epm_autoremove_altrpm_lib libs
            ;;
        i586-libs)
            __epm_autoremove_altrpm_lib i586-libs
            ;;
        debuginfo)
            __epm_autoremove_altrpm_package_group '-debuginfo-'
            ;;
        devel)
            __epm_autoremove_altrpm_package_group '^(rpm-build-|gcc-|glibc-devel-)'
            ;;
        python2)
            __epm_autoremove_altrpm_pp '^(python-module-|python-modules-)'
            ;;
        python3)
            __epm_autoremove_altrpm_pp '^(python3-module-|python3-modules-)'
            ;;
        php)
            __epm_autoremove_altrpm_pp '^(php7-|php5-|php8-)'
            ;;
        gem)
            __epm_autoremove_altrpm_pp '^(gem-)'
            ;;
        ruby)
            __epm_autoremove_altrpm_pp '^(ruby-)'
            ;;
        perl)
            __epm_autoremove_altrpm_pp '^(perl-)'
            ;;
        libs-devel)
            __epm_autoremove_altrpm_lib devel
            ;;
        *)
            fatal "autoremove: unsupported '$i'. Use epm autoremove --help to list supported ones"
            ;;
        esac
    done

    return 0
}

epm_autoremove_print_help()
{
    message 'epm autoremove removes unneeded packages from the system
             run epm autoremove to use apt-get autoremove
             or run epm autoremove --direct [group1] [group2] ... to use epm implementation
             Default groups: $epm_autoremove_default_groups'
    message '
Supported package groups:
    libs       - unused libraries
    libs-devel - unused -devel packages
    i586-libs  - unused i586-libs libraries
    debuginfo  - all debuginfo packages
    devel      - all packages used for build/developing
    python     - all python modules
    python2    - python2 modules
    python3    - python3 modules
    perl       - perl modules
    gem        - gem modules
    ruby       - ruby modules

Use
--auto|--assumeyes|--non-interactive  for non interactive mode
'
}


epm_autoremove()
{

    if [ "$1" = "-h" ] || [ "$1" = "--help" ] || [ "$1" = "help" ] ; then
        epm_autoremove_print_help
        return 0
    fi

case $BASEDISTRNAME in
    "alt")
        if [ "$PMTYPE" != "apt-rpm" ] ; then
            [ -n "$direct" ] && fatal "--direct is supported only with apt-rpm"
            [ -n "$1" ] && fatal "Please, run autoremove without args. Check epm autoremove --help to available commands."
            sudocmd_dnf $(subst_option non_interactive -y) autoremove || return
            docmd epm remove-old-kernels $dryrun
            return
        fi

        if [ -z "$direct" ] ; then
            [ -n "$1" ] && fatal "Please, run autoremove without args or with --direct. Check epm autoremove --help to available commands."
            if epm installed sudo ; then
                epm mark manual sudo || fatal
            fi
            sudocmd apt-get $(subst_option non_interactive -y) autoremove $dryrun
            local RET=$?
            if [ "$RET" != 0 ] ; then
                echo
                info "Also you can run 'epm autoremove --direct' to use epm implementation of autoremove (see --help)"
                return
            fi
        else
            __epm_autoremove_altrpm "$@"
        fi

        #[ -n "$dryrun" ] && return

        # remove old kernels only by a default way
        [ -n "$1" ] && return

        docmd epm remove-old-kernels $dryrun

        if [ -z "$direct" ] ; then
            echo
            info "Also you can run 'epm autoremove --direct' to use epm implementation of autoremove (see --help)"
        fi

        return
        ;;
    "astra")
        # apt-get autoremove proposes to remove the fly desktop on AstraLinux 1.7 and older (bug 16370), works on 1.8+
        case "$DISTRVERSION" in
            1.[0-7]|1.[0-7].*|2.*)
                [ -n "$force" ] || fatal "It seems AstraLinux does no support autoremove correctly. You can rerun the command with --force option to get into trouble."
                ;;
        esac
        ;;
    *)
        ;;
esac

[ -z "$pkg_filenames" ] || fatal "No arguments are allowed here"

case $PMTYPE in
    apt-dpkg|aptitude-dpkg)
        sudocmd apt-get autoremove $(subst_option non_interactive -y) $dryrun
        ;;
    aura)
        if [ -n "$dryrun" ] ; then
            fatal "--dry-run is not supported yet"
        fi
        sudocmd aura -Oj
        ;;
    packagekit)
        docmd pkcon repair --autoremove
        ;;
    yum-rpm)
        # cleanup orphanes?
        while true ; do
            # shellcheck disable=SC2046
            docmd package-cleanup --leaves $(subst_option non_interactive --assumeyes)
            # FIXME: package-cleanup have to use stderr for errors
            local PKGLIST=$(a= package-cleanup -q --leaves | grep -v "^eepm-")
            [ -n "$PKGLIST" ] || break
            docmd epm remove $PKGLIST
        done
        ;;
    dnf-rpm|dnf5-rpm)
        sudocmd_dnf $(subst_option non_interactive -y) autoremove
        ;;
    # see autoorhans
    #urpm-rpm)
    #    sudocmd urpme --auto-orphans
    #    ;;
    emerge)
        if [ -n "$dryrun" ] ; then
            fatal "--dry-run is not supported yet"
        fi
        sudocmd emerge --depclean
        assure_exists revdep-rebuild
        sudocmd revdep-rebuild
        ;;
    # see autoorhans
    #pacman)
    #    sudocmd pacman -Qdtq | sudocmd pacman -Rs -
    #    ;;
    slackpkg)
        # clean-system removes non official packages
        #sudocmd slackpkg clean-system
        ;;
    guix)
        sudocmd guix gc
        ;;
    pkgng)
        sudocmd pkg autoremove
        ;;
    zypper-rpm)
        # https://www.linux.org.ru/forum/desktop/11931830
        assure_exists zypper zypper 1.9.3
        sudocmd zypper packages --unneeded
        # FIXME: x86_64/i586 are duplicated
        local PKGLIST=$(a= zypper packages --unneeded | tail -n +5 | cut -d \| -f 3 | sort -u)
        showcmd epm remove --clean-deps $PKGLIST
        ;;
    xbps)
        if [ -n "$dryrun" ] ; then
            fatal "--dry-run is not supported yet"
        fi
        sudocmd xbps-remove -O
        ;;
    opkg)
        if [ -n "$dryrun" ] ; then
            sudocmd opkg --noaction --autoremove
        else
            sudocmd opkg --autoremove
        fi
        ;;
    eopkg)
        if [ -n "$dryrun" ] ; then
            sudocmd opkg --dry-run autoremove
        else
            sudocmd eopkg autoremove
        fi
        ;;
    *)
        fatal 'Have no suitable command for $PMTYPE in epm_autoremove()'
        ;;
esac

}

# File bin/epm-changelog:


__epm_changelog_apt()
{
    local i
    set_aptcache
    for i in $@ ; do
        docmd $APTCACHE show $i | grep -A 1000 "^Changelog:"
    done
}

__epm_changelog_dpkg()
{
    local i
    tmpdir="$(mktemp -d)" || fatal
    remove_on_exit "$tmpdir"

    for i in $@ ; do
        docmd dpkg-deb -x $i $tmpdir/extract || fatal
        docmd zcat $tmpdir/extract/usr/share/doc/*/changelog*.gz
        rm -rf $tmpdir/extract
    done
}

__epm_changelog_files()
{
    [ -z "$*" ] && return

    local pkg="$1"
    # TODO: detect every file
    case $(get_package_type $pkg) in
        rpm)
            assure_exists rpm
            docmd_foreach "rpm -q -p --changelog" $@
            ;;
        deb)
            __epm_changelog_dpkg "$@"
            ;;
        *)
            fatal 'Have no suitable command for $pkg in epm_changelog()'
            ;;
    esac
}

__epm_changelog_local_names()
{
    [ -z "$*" ] && return

    case $PMTYPE in
        *-rpm)
            docmd_foreach "rpm -q --changelog" $@
            ;;
        apt-dpkg|aptitude-dpkg)
            docmd zcat /usr/share/doc/$1/changelog.Debian.gz
            ;;
        emerge)
            assure_exists equery
            docmd equery changes -f $1
            ;;
        pacman)
            docmd pacman -Qc $1
            ;;
        *)
            fatal 'Have no suitable command for $PMTYPE in epm_changelog()'
            ;;
    esac
}

__epm_changelog_unlocal_names()
{
    [ -z "$*" ] && return

    case $PMTYPE in
        apt-rpm)
            __epm_changelog_apt "$1"
            ;;
        apt-dpkg)
            #assure_exist apt
            #docmd apt changelog "$1"
            docmd apt-get changelog "$1"
            ;;
        yum-rpm)
            assure_exist yum-plugin-changelog
            docmd yum changelog "$1"
            ;;
        dnf-rpm|dnf5-rpm)
            # changelog command is from dnf5-plugins (dnf-plugins-core)
            if ! a='' $DNFCMD changelog --help >/dev/null 2>&1 ; then
                [ "$PMTYPE" = "dnf5-rpm" ] && epm install --skip-installed dnf5-plugins || epm install --skip-installed dnf-plugins-core
            fi
            docmd $DNFCMD changelog "$1"
            ;;
        urpm-rpm)
            docmd urpmq --changelog "$1"
            ;;
        #zypper-rpm)
        #    sudocmd zypper clean
        #    ;;
        emerge)
            assure_exists equery
            docmd equery changes -f "$1"
            ;;
        *)
            fatal 'Have no suitable command for $PMTYPE in epm_changelog(). Try install the package firstly.'
            ;;
    esac

}


epm_changelog()
{
    [ -n "$pkg_filenames" ] || fatal "Changelog: Missing package(s) name"

    __epm_changelog_files $pkg_files

    # TODO: add less or bat
    local pkg
    for pkg in $pkg_names ; do
        if is_installed $pkg ; then
            __epm_changelog_local_names $pkg
        else
            __epm_changelog_unlocal_names $pkg
        fi
    done
}

# File bin/epm-check:


__epm_check_container_issue_43533()
{
    [ "$(epm print info -i)" = "lxc" ] || return
    [ -s /etc/rpm/macros.d/container ] && return
    info "Adding /sys and /proc owners workaround to /etc/rpm/macros.d/container..."
    echo '%_netsharedpath /sys:/proc' | sudocmd tee /etc/rpm/macros.d/container
}

__epm_rpm_rebuilddb()
{
        sudocmd rm -vf /var/lib/rpm/__db*
        sudocmd rpm $(subst_option verbose -vv) --rebuilddb
}

epm_check()
{

is_root || fatal "Run me under root user."

update_repo_if_needed
local APTOPTIONS="$(subst_option non_interactive -y)"
local DNFOPTIONS="$(subst_option non_interactive -y) "
[ "$PMTYPE" = "dnf5-rpm" ] || DNFOPTIONS="$DNFOPTIONS $(subst_option verbose --verbose) "

case $BASEDISTRNAME in
    "alt")
        __epm_check_container_issue_43533
esac

case $PMTYPE in
    apt-rpm)
        #sudocmd apt-get check || exit
        #sudocmd apt-get update || exit
        __epm_rpm_rebuilddb
        sudocmd apt-get -f $APTOPTIONS install || return
        info "You can also use epm dedup"
        ;;
    apt-dpkg)
        #sudocmd apt-get check || exit
        #sudocmd apt-get update || exit
        sudocmd apt-get -f $APTOPTIONS install || return
        ;;
    packagekit)
        docmd pkcon repair
        ;;
    aptitude-dpkg)
        sudocmd aptitude -f $APTOPTIONS install || return
        #sudocmd apt-get autoremove
        ;;
    yum-rpm)
        __epm_rpm_rebuilddb

        docmd yum check $DNFOPTIONS
        docmd package-cleanup --problems

        #docmd package-cleanup --dupes
        sudocmd package-cleanup --cleandupes

        docmd rpm -Va --nofiles --nodigest
        ;;
    dnf-rpm|dnf5-rpm)
        __epm_rpm_rebuilddb

        sudocmd $DNFCMD check $DNFOPTIONS
        ;;
    emerge)
        sudocmd revdep-rebuild
        ;;
    #urpm-rpm)
    #    __epm_rpm_rebuilddb
    #    sudocmd urpme --auto-orphans
    #    ;;
    zypper-rpm)
        __epm_rpm_rebuilddb
        sudocmd zypper $(subst_option non_interactive --non-interactive) verify
        ;;
    conary)
        sudocmd conary verify
        ;;
    pkgng)
        sudocmd pkg check -d -a
        ;;
    stplr)
        sudocmd stplr fix
        ;;
    homebrew)
        docmd brew doctor
        ;;
    xbps)
        sudocmd xbps-pkgdb -a
        ;;
    apk)
        sudocmd apk fix
        ;;
    *-rpm)
        __epm_rpm_rebuilddb
        ;;
    *)
        fatal 'Have no suitable command for $PMTYPE in epm_check()'
        ;;
esac

}

# File bin/epm-checkpkg:

__rpm_allows_nosignature()
{
    a= rpm --help | grep -q -- "--nosignature"
}

check_pkg_integrity()
{
    local PKG="$1"
    local RET
    local NOSIGNATURE

    case $(get_package_type $PKG) in
    rpm)
        assure_exists rpm
        __rpm_allows_nosignature && NOSIGNATURE="--nosignature" || NOSIGNATURE="--nogpg"
        if docmd rpm --checksig $NOSIGNATURE $PKG ; then
            return 0
        fi
        # Fallback: verify only digests via verbose output (for packages built in other distros)
        local kv_out
        kv_out="$(docmd rpm -Kv $NOSIGNATURE "$PKG" 2>&1)"
        if echo "$kv_out" | grep -q "digest: BAD" ; then
            echo "$kv_out"
            return 1
        fi
        if echo "$kv_out" | grep -q "digest: OK" ; then
            info "Package $PKG integrity check passed (digests are OK)"
            return 0
        fi
        echo "$kv_out"
        return 1
        ;;
    deb)
        assure_exists dpkg
        # FIXME: debsums -ca package ?
        docmd dpkg --contents $PKG >/dev/null && echo "Package $PKG is correct."
        ;;
    apk)
        docmd apkg verify $PKG
        ;;
    exe)
        file -L $PKG | grep -q "executable for MS Windows"
        ;;
    msi)
        # TODO: add to patool via cabextract
        assure_exists cabextract
        #file $PKG | grep -q "Microsoft Office Document"
        docmd cabextract -t $PKG
        ;;
    ebuild)
        true
        ;;
    *)
        docmd erc test "$PKG" && return
        ;;
    esac
}

__epm_check_all_pkgs()
{
case $PMTYPE in
    eopkg)
        sudocmd eopkg check
        return
        ;;
    pisi)
        sudocmd pisi check
        return
        ;;
esac

    local j cl
    #local play_installed="$(epm play --list-installed-packages)"
    epm qa --short | xargs -n20 | while read cl ; do
        #cl="$(estrlist exclude "$play_installed" "$i")"
        __epm_check_installed_pkg $cl && continue
        # check each package
        for j in $cl ; do
            __epm_check_installed_pkg $j && continue
            # TODO: check play installed too
            epm --auto reinstall $j </dev/null || exit
        done
    done
}

__epm_check_installed_pkg()
{
case $PMTYPE in
    *-rpm)
        docmd rpm -V $@
        ;;
    *-dpkg)
        assure_exists debsums
        docmd debsums $@
        ;;
    emerge)
        assure_exists equery
        docmd equery check $@
        ;;
    eopkg)
        sudocmd eopkg check $@
        ;;
    pisi)
        sudocmd pisi check $@
        ;;
    *)
        fatal 'Have no suitable command for $PMTYPE in epm_checkpkg()'
        ;;
esac

}


epm_checkpkg()
{
    if [ "$1" = "--all" ] ; then
        __epm_check_all_pkgs
        return
    fi

    if [ -n "$pkg_names" ] ; then
        # TODO: если есть / или расширение, это отсутствующий файл
        info "Suggest $pkg_names are name(s) of installed package(s)"
        __epm_check_installed_pkg $pkg_names
        return
    fi

    # if possible, it will put pkg_urls into pkg_files or pkg_names
    if [ -n "$pkg_urls" ] ; then
        __handle_pkg_urls_to_checking
    fi

    [ -n "$pkg_files" ] || fatal "Checkpkg: filename(s) is missed"

    local RETVAL=0

    local pkg
    for pkg in $pkg_files ; do
        check_pkg_integrity $pkg || RETVAL=1
    done

    #fatal "Broken package $pkg"
    return $RETVAL
}

# File bin/epm-checksystem:


__alt_fix_triggers()
{
    local TDIR
    TDIR="$(mktemp -d)" || fatal
    remote_on_exit $TDIR
    assure_exists time
    touch $TDIR/added
    for ft in $(ls /usr/lib/rpm/*.filetrigger | sort) ; do
        message 'Try run $ft ...'
        echo $TDIR/added $TDIR/removed | a='' time $ft
    done
    rm -f $TDIR/added fatal
    rmdir $TDIR || fatal
    message "Count lines:"
    wc -l /var/lib/rpm/files-awaiting-filetriggers
}

epm_checksystem_ALTLinux()
{
    fatal "Not yet implemented"
    #__alt_fix_triggers
}


epm_checksystem()
{

is_root && fatal "Do not use checksystem under root"

case $PMTYPE in
    homebrew)
        sudocmd brew doctor
        return
        ;;
    pisi)
        sudocmd pisi check
        return
        ;;
esac

case $BASEDISTRNAME in
    "alt")
        epm_checksystem_$DISTRNAME
        ;;
    *)
        fatal 'Have no suitable command for $PMTYPE in epm_checksystem()'
        ;;
esac

}

if [ "$1" = "--debug" ] ; then
    shift
    SUDO=sudo
    DISTRNAME=ALTLinux
    epm_checksystem
fi

# File bin/epm-check_updated_repo:

__epm_apt_set_lists_pkg()
{
    # apt-dpkg
    pkg="Packages"

    LISTS='/var/lib/apt/lists'
    if [ "$BASEDISTRNAME" = "alt" ] ; then
        pkg="pkglist."
        # see update-kernel: Use Dir::State::lists for apt update freshness check (ALT bug 46987)
        eval "$(a='' apt-config shell LISTS Dir::State::lists/f)"
    fi
}

__epm_check_apt_db_days()
{
    local pkg
    local pkglists
    __epm_apt_set_lists_pkg
    pkglists=$(find $LISTS -name "*_$pkg*" -ctime +1 2>/dev/null)
    if [ -z "$pkglists" ] ; then
        # note: duplicate __is_repo_info_downloaded
        pkglists=$(find $LISTS -name "*_$pkg*" 2>/dev/null)
        [ -n "$pkglists" ] && return
        message "never downloaded"
        return 1
    fi

    local i t
    local ts=0
    # set ts to newest file ctime
    # shellcheck disable=SC2044
    for i in $(find $LISTS -name "*_$pkg*" 2>/dev/null); do
        # skip entries that cannot be stat'ed (e.g. a stale eepm-fake_pkglist.)
        t=$(stat -c%Z "$i" 2>/dev/null) || continue
        [ "$t" -gt "$ts" ] && ts=$t
    done

    if [ "$ts" -gt 0 ]; then
        # shellcheck disable=SC2017
        local now=$(date +%s)
        local days="$(( (now - ts) / (60 * 60 * 24) ))"
        [ "$days" = "0" ] && return 0
        [ "$days" = "1" ] && message "1 day old" && return 1
        message '$days days old'
    else
        # no any pkglist
        message "stalled"
    fi
    return 1
}

__epm_check_dnf_db_days()
{
    local cachedir=/var/cache/dnf
    [ "$PMTYPE" = "dnf5-rpm" ] && cachedir=/var/cache/libdnf5

    local i t
    local ts=0
    # set ts to newest repomd.xml ctime
    # shellcheck disable=SC2044
    for i in $(find $cachedir -path "*/repodata/repomd.xml" 2>/dev/null); do
        t=$(stat -c%Z "$i" 2>/dev/null) || continue
        [ "$t" -gt "$ts" ] && ts=$t
    done

    if [ "$ts" = "0" ] ; then
        message "never downloaded"
        return 1
    fi

    local now=$(date +%s)
    local days="$(( (now - ts) / (60 * 60 * 24) ))"
    [ "$days" = "0" ] && return 0
    [ "$days" = "1" ] && message "1 day old" && return 1
    message '$days days old'
    return 1
}

__epm_touch_apt_pkg()
{
    local pkg
    __epm_apt_set_lists_pkg
    # ordinal package file have date of latest upstream change, not latest update, so update fake file
    sudorun touch "$LISTS/eepm-fake_$pkg"
}

__epm_touch_pkg()
{
    case $PMTYPE in
        apt-*)
            __epm_touch_apt_pkg
            ;;
    esac
}

__is_repo_info_downloaded()
{
    case $PMTYPE in
        apt-*)
            local pkg
            __epm_apt_set_lists_pkg
            local pkglists
            pkglists=$(find $LIST -name "*_$pkg*" 2>/dev/null)
            [ -n "$pkglists" ] || return 1
            ;;
        *)
            ;;
    esac
    return 0
}

__is_repo_info_uptodate()
{
    case $PMTYPE in
        apt-*)
            __epm_check_apt_db_days >/dev/null
            ;;
        *)
            ;;
    esac
    return 0
}

update_repo_if_needed()
{
    local days

    # skip if already updated via temporary apt config
    [ -n "$__EPM_APT_TMPDIR" ] && return

    # for apt only
    case $PMTYPE in
        apt-*)
            ;;
        *)
            return
            ;;
    esac

    days="$(__epm_check_apt_db_days)" && return
    warning 'APT database is $days, please run epm update!'

    # TODO: enable __is_repo_info_downloaded

    return
    # check if we need skip update checking
    #if [ "$1" = "soft" ] && ! set_sudo nofail ; then
    #    # if sudo requires a password, skip autoupdate
    #    info "can't use sudo, so skip repo status checking"
    #    return 1
    #fi

    cd / || fatal
    if ! __is_repo_info_downloaded || ! __is_repo_info_uptodate ; then
        # FIXME: cleans!!!
        epm_update
    fi
    cd - >/dev/null || fatal

}

__epm_installed_names()
{
    local i
    for i in "$@" ; do
        if [ ! -f "$i" ] ; then
            echo "$i"
            continue
        fi
        case "$i" in
            *.rpm)
                a='' rpm -qp --queryformat '%{NAME}\n' "$i" 2>/dev/null
                ;;
            *.deb)
                a='' dpkg-deb --show --showformat='${Package}\n' "$i" 2>/dev/null
                ;;
        esac
    done
}

save_installed_packages()
{
    local list="$epm_vardir/installed-via-epm"
    local new
    [ -d $epm_vardir ] || return 0
    new="$(__epm_installed_names "$@" | grep -v '^$')"
    # add only names not saved yet, keep packages from previous installs
    [ -s "$list" ] && new="$(echo "$new" | grep -v -x -F -f "$list")"
    [ -n "$new" ] || return 0
    set_sudo
    echo "$new" | sudorun tee -a "$list" >/dev/null
}

check_manually_installed()
{
    [ -r $epm_vardir/installed-via-epm ] || return 1
    grep -q -- "^$1\$" $epm_vardir/installed-via-epm
}

skip_manually_installed()
{
    local i
    for i in "$@" ; do
        check_manually_installed "$i" && continue
        echo "$i"
    done
}

# File bin/epm-clean:

__remove_alt_apt_cache_file()
{
    sudocmd rm -vf /var/cache/apt/*.bin
    sudocmd rm -vf /var/cache/apt/partial/*
    sudocmd rm -vf /var/lib/apt/lists/*pkglist*
    sudocmd rm -vf /var/lib/apt/lists/*release*

    # persistent cache of temporary APT indices (branch/task/named-repo installs)
    sudocmd rm -rf "$(__epm_apt_cache_dir)"

    clean_alt_contents_index

    sudocmd rm -vf $epm_vardir/available-packages

    sudocmd rm -vf $eget_ipfs_db
    sudocmd rm -vf $epm_vardir/eget-ipfs-db-remote.txt
    return 0
}

__remove_deb_apt_cache_file()
{
    sudocmd rm -vf /var/cache/apt/*.bin
    sudocmd rm -vf /var/cache/apt/archives/partial/*
    sudocmd rm -vf /var/lib/apt/lists/*Packages*
    sudocmd rm -vf /var/lib/apt/lists/*Release*
    sudocmd rm -vf /var/lib/apt/lists/*Translation*
    return 0
}

epm_clean()
{

[ -z "$*" ] || fatal "No arguments are allowed here"


case $PMTYPE in
    apt-rpm)
        sudocmd apt-get clean $dryrun
        [ -n "$direct" ] && __remove_alt_apt_cache_file || info "Use epm clean --direct to remove all downloaded indexes."
        ;;
    apt-dpkg)
        sudocmd apt-get clean $dryrun
        [ -n "$direct" ] && __remove_deb_apt_cache_file || info "Use epm clean --direct to remove all downloaded indexes."
        ;;
    aptitude-dpkg)
        sudocmd aptitude clean
        [ -n "$direct" ] && __remove_deb_apt_cache_file || info "Use epm clean --direct to remove all downloaded indexes."
        ;;
    apm-rpm)
        info "Skipping epm clean for apm package manager."
        ;;
    yum-rpm)
        sudocmd yum clean all
        #sudocmd yum makecache
        ;;
    dnf-rpm|dnf5-rpm)
        if [ -n "$dryrun" ] ; then
            showcmd $DNFCMD clean all
            return 0
        fi
        sudocmd $DNFCMD clean all
        ;;
    urpm-rpm)
        sudocmd urpmi --clean
        ;;
    homebrew)
        sudocmd brew cleanup -s
        ;;
    pacman)
        sudocmd pacman -Sc --noconfirm
        ;;
    zypper-rpm)
        sudocmd zypper clean
        ;;
    nix)
        sudocmd nix-collect-garbage
        ;;
    slackpkg)
        ;;
    eopkg)
        sudocmd eopkg delete-cache
        ;;
    pisi)
        sudocmd pisi delete-cache
        ;;
    pkgng)
        sudocmd pkg clean -a
        ;;
    appget)
        sudocmd appget clean
        ;;
    xbps)
        sudocmd xbps-remove -O
        ;;
    termux-pkg)
        sudocmd pkg clean
        ;;
    *)
        fatal 'Have no suitable command for $PMTYPE in epm_clean()'
        ;;
esac
    info "Note: Also you can try (with CAUTION) '# epm autoremove' and '# epm autoorphans' commands to remove obsoleted and unused packages."

}

# File bin/epm-commit:


epm_commit()
{

case $PMTYPE in
    apm-rpm)
        sudocmd apm system image apply
        ;;
    *)
        fatal 'Have no suitable command for $PMTYPE in epm_commit()'
        ;;
esac

}

# File bin/epm-conflicts:


epm_conflicts_files()
{
    [ -n "$pkg_files" ] || return

    case $(get_package_type $pkg_files) in
        rpm)
            assure_exists rpm
            docmd rpm -q --conflicts -p $pkg_files
            ;;
        #deb)
        #    a= docmd dpkg -I $pkg_files | grep "^ *Depends:" | sed "s|^ *Depends:||g"
        #    ;;
        *)
            fatal 'Have no suitable command for $PMTYPE in epm_conflicts()'
            ;;
    esac
}

epm_conflicts_names()
{
    local CMD
    [ -n "$pkg_names" ] || return

case $PMTYPE in
    apt-rpm)
        # FIXME: need fix for a few names case
        # FIXME: too low level of requires name (libSOME.so)
        if is_installed $pkg_names ; then
            CMD="rpm -q --conflicts"
        else
            EXTRA_SHOWDOCMD=' | grep "Conflicts:"'
            set_aptcache
            docmd $APTCACHE show $pkg_names | grep "Conflicts:"
            return
        fi

        ;;
    urpm-rpm|zypper-rpm)
        # FIXME: use hi level commands
        CMD="rpm -q --conflicts"
        ;;
    dnf-rpm|dnf5-rpm)
        if is_installed $pkg_names ; then
            CMD="rpm -q --conflicts"
        else
            CMD="$DNFCMD repoquery --conflicts"
        fi
        ;;
    #yum-rpm)
    #    CMD="yum deplist"
    #    ;;
    #pacman)
    #    CMD="pactree"
    #    ;;
    apt-dpkg)
        # FIXME: need fix for a few names case
        if is_installed $pkg_names ; then
            showcmd dpkg -s $pkg_names
            a='' dpkg -s $pkg_names | grep "^Conflicts:" | sed "s|^Conflicts:||g"
            return
        else
            EXTRA_SHOWDOCMD=' | grep "Conflicts:"'
            set_aptcache
            docmd $APTCACHE show $pkg_names | grep "Conflicts:"
            return
        fi
        ;;
    # TODO: why-not show who conflicts with us
    #aptitude-dpkg)
    #    docmd aptitude why-not $pkg_names
    #    ;;

    #emerge)
    #    assure_exists equery
    #    CMD="equery depgraph"
    #    ;;
    *)
        fatal 'Have no suitable command for $PMTYPE in epm_conflicts()'
        ;;
esac


docmd $CMD $pkg_names

}

epm_conflicts()
{
    [ -n "$pkg_filenames" ] || fatal "Conflicts: Missing package(s) name"
    epm_conflicts_files
    epm_conflicts_names
}

# File bin/epm-create_fake:



__epm_create_fake_help()
{
    message 'epm create-fake - create package with fake provides and requires
Usage: epm create-fake [options] <package-name>
       epm create-fake [options] <file.yaml>'
    echo ''
    echog 'Options:'
    get_help HELPOPT $SHAREDIR/epm-create_fake
    message '
Examples:
    # epm create-fake --install python-somepackage
    # epm create-fake --install --provides="python3dist(somepackage)" python-somepackage
    # epm create-fake --install --requires=python3 --requires=python3-module python-somepackage
    # epm create-fake --name=libfoo --provides="libfoo.so.1()(64bit)" libfoo
    # epm create-fake --install mypackage.yaml
'
}

epm_create_fake()
{
    local VERSION=0
    local RELEASE=0
    local REQUIRES=""
    local PROVIDES=""
    local FAKENAME=""
    local NAME=""

    for i in "$@"; do
        case $i in
            -h|--help)          # HELPOPT: show this help
                __epm_create_fake_help
                return
                ;;
            --install)          # HELPOPT: auto install fake package
                ;;
            --name=*)           # HELPOPT: set exact package name (without fake- prefix)
                FAKENAME="${i#*=}"
                ;;
            --version=*)        # HELPOPT: set package version (default: 0)
                VERSION="${i#*=}"
                ;;
            --release=*)        # HELPOPT: set package release (default: 0)
                RELEASE="${i#*=}"
                ;;
            --requires=*)       # HELPOPT: set package requires (repeat for multiple)
                REQUIRES="$REQUIRES ${i#*=}"
                ;;
            --provides=*)       # HELPOPT: set package provides (repeat for multiple)
                PROVIDES="$PROVIDES ${i#*=}"
                ;;
            *)
                [ -z "$NAME" ] && NAME="$i"
                ;;
        esac
    done

    if [ -z "$NAME" ] ; then
        fatal 'Error: You have to specify PACKAGE_NAME or a yaml file'
    fi

    # will set RPMBUILD
    __assure_exists_rpmbuild

    HOME="$(mktemp -d --tmpdir=$BIGTMPDIR)" || fatal
    unset BASH_ENV
    remove_on_exit $HOME
    export HOME
    __create_rpmmacros

    local tmpbuilddir=$HOME/create-fake.tmpdir
    mkdir $tmpbuilddir

    local yamlfile=""
    local pkgname=""

    # handle yaml file input
    if echo "$NAME" | grep -q '\.yaml$' ; then
        yamlfile="$(realpath "$NAME")"
        [ -r "$yamlfile" ] || fatal 'Can'\''t read yaml file: $NAME'
        # read name and version from yaml
        local name="" version=""
        yaml_load_vars "$yamlfile" name version
        pkgname="$name"
        VERSION="$version"
    else
        # generate yaml from CLI args
        if [ -n "$FAKENAME" ] ; then
            pkgname="$FAKENAME"
        else
            pkgname="fake-$NAME"
            # auto-add original name to provides (like the old Provides: %{fake_name})
            PROVIDES="$NAME $PROVIDES"
        fi

        yamlfile="$tmpbuilddir/eepm.yaml"
        cat > "$yamlfile" <<EOF
name: $pkgname
version: $VERSION
release: $RELEASE
summary: Faked provides package
license: CC0
group: Other
buildarch: noarch
description: This package is empty. It has been created to put fake entry in rpmdb.
EOF
        # echo without quotes trims and normalizes whitespace
        [ -n "$(echo $REQUIRES)" ] && echo "requires: $(echo $REQUIRES)" >> "$yamlfile"
        [ -n "$(echo $PROVIDES)" ] && echo "provides: $(echo $PROVIDES)" >> "$yamlfile"
    fi

    info 'Generated YAML for fake package:'
    cat "$yamlfile"

    cd $tmpbuilddir/ || fatal

    __generate_spec_by_yaml "$yamlfile" "$tmpbuilddir"

    local buildroot="$tmpbuilddir/$pkgname-$VERSION"
    local spec="$tmpbuilddir/$pkgname.spec"
    mkdir -p "$buildroot"

    showcmd $RPMBUILD --buildroot $buildroot -bb $spec
    if [ -n "$verbose" ] ; then
        a='' $RPMBUILD --buildroot $buildroot -bb $spec || fatal
    else
        a='' $RPMBUILD --buildroot $buildroot -bb $spec >/dev/null || fatal
    fi

    local repacked_rpm="$(realpath $tmpbuilddir/../*.rpm)"
    remove_on_exit "$repacked_rpm"

    if [ -n "$install" ] ; then
        epm install "$repacked_rpm"
    else
        cp $verbose "$repacked_rpm" "$EPMCURDIR/" || fatal
        local rpmname
        rpmname="$(basename "$repacked_rpm")"
        info 'Fake package saved: $rpmname'
    fi
}

# File bin/epm-db:

epm_db_help()
{
    message "epm db - package database operations"
            get_help HELPCMD $SHAREDIR/epm-db
}

__epm_check_lock()
{
    local lock_file="$1"
    [ -f "$lock_file" ] || return 1
    fuser -s "$lock_file" 2>/dev/null
}

__epm_check_apt_lock()
{
    # ALT Linux apt lock
    __epm_check_lock /var/lib/apt/lists/lock && return 0
    # Debian/Ubuntu dpkg lock
    __epm_check_lock /var/lib/dpkg/lock-frontend && return 0
    return 1
}

__epm_check_rpm_lock()
{
    __epm_check_lock /var/lib/rpm/.rpm.lock
}

epm_db_locked()
{
    local locked=
    case $PMTYPE in
        apt-*)
            if __epm_check_apt_lock ; then
                info "apt database is locked"
                locked=1
            fi
            ;;
    esac

    case $PMTYPE in
        *-rpm|*-dnf)
            if __epm_check_rpm_lock ; then
                info "rpm database is locked"
                locked=1
            fi
            ;;
    esac

    if [ -n "$locked" ] ; then
        return 0
    fi

    info "Package database is not locked"
    return 1
}

epm_db()
{
    local cmd="$1"
    shift

    case "$cmd" in
        -h|--help|help|"")           # HELPCMD: print this help
            epm_db_help
            ;;
        fix)                         # HELPCMD: fix the package database
            epm_check "$@"
            ;;
        locked)                      # HELPCMD: check if the package database is locked
            epm_db_locked
            ;;
        *)
            fatal "Unknown command '$cmd'. Use epm db --help for help."
            ;;
    esac
}

# File bin/epm-dedup:

try_fix_apt_rpm_dupls()
{
    info "Check for duplicates (internal implementation) ..."
    local TESTPKG="ignoreflock"
    local has_testpkg=""
    if epm --quiet installed $TESTPKG ; then
        has_testpkg=1
        sudocmd epm remove --auto $TESTPKG || return
    fi
    local PKGLIST
    PKGLIST=$(LC_ALL=C sudorun apt-get install $TESTPKG 2>&1 | grep "W: There are multiple versions of" | \
        sed -e 's|W: There are multiple versions of "\(.*\)" in your system.|\1|')
    local TODEL
    for i in $PKGLIST ; do
        local pkg=${i/.32bit/}
        local todel="$(a='' rpm -q $pkg | head -n1)"
        local todel2="$(a='' rpm -q $pkg | head -n2 | tail -n1)"
        if [ "$todel" = "$todel2" ] ; then
            message "Fix the same name duplicates for $pkg..."
            sudocmd rpm -e "$todel" --allmatches --nodeps --justdb && epm install $pkg && continue
        fi
        # first use older package
        [ "$(a='' rpmevrcmp "$todel" "$todel2")" = "1" ] && todel="$todel2"
        sudocmd rpm -e "$todel" || TODEL="$TODEL $todel"
    done
    [ -n "$TODEL" ] && sudocmd rpm -e $TODEL
    [ -n "$has_testpkg" ] && epm install $TESTPKG
}

epm_dedup()
{
case $PMTYPE in
    dnf-rpm|dnf5-rpm)
        sudocmd_dnf $(subst_option non_interactive -y) remove --duplicates
        return
        ;;
esac

case "$BASEDISTRNAME" in
    "alt")
        assure_exists /usr/share/apt/scripts/dedup.lua apt-scripts
        if [ -z "$direct" ] && [ -f /usr/share/apt/scripts/dedup.lua ] ; then
            info "Check for duplicates via apt-get dedup from apt-scripts (also you can use internal EPM dedup implementation with --direct option)"
            sudocmd apt-get dedup
        else
            info "You can use dedup from apt-scripts package"
            try_fix_apt_rpm_dupls
        fi
        ;;
    *)
        fatal 'Have no suitable command for $PMTYPE in epm_dedup()'
        ;;
esac

}

# File bin/epm-desktop:



run_script()
{
    local script="$CONFIGDIR/desktop.d/$1.sh"
    [ -s "$script" ] || return
    [ -f "$script.rpmnew" ] && warning 'There is .rpmnew file(s) in $psdir dir. The desktop script can be outdated.'

    shift
    [ "$PROGDIR" = "/usr/bin" ] && SCPATH="$PATH" || SCPATH="$PROGDIR:$PATH"
    ( unset EPMCURDIR ; export PATH=$SCPATH ; $script "$@" ) || warning "Postinstall/postuninstall script for $de_name encountered an issue."
    return
}

get_json()
{
    local de_name="$1"
    realpath $CONFIGDIR/desktop.d/$de_name.json
}

check_if_de_exists()
{
    local de_name="$1"

    [ -n "$de_name" ] || fatal "Missed DE name."

    local json="$(get_json $de_name)"

    [ -s "$json" ] && return

    fatal 'Error: Manifest for $de_name is not found.'
}


get_value()
{
    local de_name="$1"
    local key="$2"

    get_json_value "$(get_json $de_name)" "$key"
}


get_values()
{
    local de_name="$1"
    local key="$2"

    get_json_values "$(get_json $de_name)" "$key" | xargs
}


__get_api_url()
{
    local package_name="$1"
    local branch="$(echo "$DISTRVERSION" | tr '[:upper:]' '[:lower:]')"
    echo "https://rdb.altlinux.org/api/package/package_info?name=$package_name&arch=$DISTRARCH&source=false&branch=$branch&full=false"
}

get_main_package()
{
    local de_name="$1"
    # check by the first package in the dependencies list
    local package="$(get_values "$de_name" "dependencies" | cut -d' ' -f1)"
    [ -n "$package" ] || fatal 'Cannot get package name for $de_name'
    echo "$package"
}

get_repo_version()
{
    local de_name=$1

    local package=$(get_main_package "$de_name")

    local latest_version="$(get_json_value "$(__get_api_url $package)" '["packages",0,"version"]')"

    if [ -n "$latest_version" ] ; then
        echo "$latest_version"
        return
    fi

    warning '$package package is missed in the repo, use version from the local metadata'

    epm print version for package "$package" 2>/dev/null && return

    # fallback
    get_value "$de_name" "version"
}


is_de_installed()
{
    local de_name="$1"

    is_installed $(get_main_package $de_name)
}


get_available_variants()
{
    local de_name="$1"
    parse_json_object_keys metapackage_variants < "$(get_json $de_name)" | xargs
}

install_de_meta()
{
    local de_name="$1"
    local variant="$2"
    local metapackages

    if [ -n "$variant" ] ; then
        # get metapackage from metapackage_variants using JSON path
        metapackages="$(get_json_value "$(get_json $de_name)" '["metapackage_variants","'$variant'"]')"
        if [ -z "$metapackages" ] ; then
            local available="$(get_available_variants "$de_name")"
            if [ -z "$available" ] ; then
                fatal "$de_name does not support variants"
            else
                fatal "Unknown variant '$variant' for $de_name. Available variants: $available"
            fi
        fi
    else
        metapackages="$(get_values "$de_name" "metapackages")"
    fi

    # silent skip missed metapackages
    [ -n "$metapackages" ] || return 0

    # we really want mark all installed packages as manually installed?
    docmd epm install --manual-requires $metapackages
}


install_de()
{
    local de_name="$1"
    local variant="$2"

    if [ -z "$force" ] && is_de_installed $de_name ; then
        message "$de_name is already installed."
        return 1
    fi

    local dependencies="$(get_values "$de_name" "dependencies")"

    if [ -n "$variant" ] ; then
        message "Installing $de_name ($variant) with dependencies: $dependencies"
    else
        message "Installing $de_name with dependencies: $dependencies"
    fi

    if ! install_de_meta "$de_name" "$variant" ; then
        fatal "Failed to install metapackage(s) for $de_name."
    fi

    if ! docmd epm install $dependencies ; then
        fatal "Failed to install $de_name."
    fi

    run_script "$de_name-postin" $de_name
    message "$de_name successfully installed."

    # install a preferred display manager if none is installed yet
    local preferred_dm="$(get_values "$de_name" "preferred_dm")"
    if [ -n "$preferred_dm" ] ; then
        ensure_dm $preferred_dm
    fi

}


remove_de()
{
    local de_name="$1"

    if [ -z "$force" ] && ! is_de_installed "$de_name" ; then
        message "$de_name is not installed."
        return 0
    fi

    local dependencies="$(get_values "$de_name" "dependencies")"

    message "Removing $de_name with dependencies: $dependencies"

    # We hope that metapackages will removed by dependency
    if ! docmd epm remove $dependencies ; then
        fatal "Failed to remove $de_name."
    fi

    run_script "$de_name-postun" $de_name
    message "$de_name successfully removed."
}


get_de_info()
{
    local de_name="$1"
    local json_flag="$2"

    info "Trying get info from remote ALT DB ..."
    version="$(get_repo_version $de_name)"
    installed="$(is_de_installed $de_name && echo 'true' || echo 'false')"

    if [ -n "$json_flag" ]; then
        local json="$(get_json $de_name)"

        cat "$json" | sed -E 's/"version":.*"/"version": "'$version'"/g' | sed 's/"installed":.*/"installed": '$installed'/g'
        return
    fi

    local variants="$(get_available_variants "$de_name")"
    message "Information for $de_name:
    Name: $(get_value $de_name name)
    Version: $version
    Installed: $installed
    Description: $(get_value $de_name description)"
    [ -n "$variants" ] && message "    Variants: $variants"
}


list_des()
{
    local json_flag="$1"
    if [ -z "$json_flag" ]; then
        for de in $CONFIGDIR/desktop.d/*.json ; do
            basename "$de" .json || fatal
        done
        return
    fi

    echo '['
    local first=1
    for de in $CONFIGDIR/desktop.d/*.json ; do
        if [ $first = 1 ] ; then
            first=0
        else
            echo ','
        fi

        de_name="$(basename $de .json)" || fatal
        get_de_info "$de_name" "$json_flag"

    done
    echo ']'
}


list_installed_des()
{
    local de de_name
    for de in $CONFIGDIR/desktop.d/*.json ; do
        de_name="$(basename "$de" .json)" || fatal
        is_de_installed "$de_name" && echo "$de_name"
    done
}

epm_desktop_help()
{
    message 'Usage: epm desktop <command> [--json] [option]'
            get_help HELPCMD $SHAREDIR/epm-desktop
    message '
Examples:
  epm desktop install kde
  epm desktop install kde=small
  epm desktop manager install lightdm
'
}


epm_desktop()
{

    local cmd="$1"
    shift

    local json_flag=''

    case "$1" in
        --json)
            json_flag=1
            shift
            ;;
    esac

    case "$cmd" in
        "-h"|"--help"|"help")         # HELPCMD: help
            epm_desktop_help
            return
            ;;
        install)                      # HELPCMD: <de_name>[=variant]   Install a desktop environment
            local de_arg="$1"
            local de_name="${de_arg%%=*}"
            local variant=""
            # parse de=variant
            if [ "$de_arg" != "$de_name" ] ; then
                variant="${de_arg#*=}"
            fi
            check_if_de_exists "$de_name"
            install_de "$de_name" "$variant"
            ;;
        remove)                       # HELPCMD: <de_name>   Remove a desktop environment
            check_if_de_exists "$1"
            remove_de "$1"
            ;;
        info)                         # HELPCMD: <de_name>   Get information about a desktop environment
            check_if_de_exists "$1"
            get_de_info "$1" $json_flag
            ;;
        list)                         # HELPCMD:             List all available desktop environments
            list_des $json_flag
            ;;
        list-installed)               # HELPCMD:             List installed desktop environments
            list_installed_des
            ;;
        manager)                      # HELPCMD: <command>   Manage display managers (install, remove, list, ...)
            epm_desktop_manager "$@"
            ;;
        installed)
            is_de_installed "$1"
            ;;
        version)
            get_repo_version "$1"
            ;;
        *)
            fatal 'Unknown option $cmd. Run with --help to get help'
            ;;
    esac
}

# File bin/epm-desktop-manager:



KNOWN_DMS="lightdm sddm gdm greetd lxde-lxdm xdm ly slim"


get_dm_json()
{
    local dm_name="$1"
    realpath $CONFIGDIR/desktop-manager.d/$dm_name.json
}

get_dm_value()
{
    local dm_name="$1"
    local key="$2"

    get_json_value "$(get_dm_json $dm_name)" "$key"
}


get_dm_values()
{
    local dm_name="$1"
    local key="$2"

    get_json_values "$(get_dm_json $dm_name)" "$key" | xargs
}


check_dm_exists()
{
    local dm_name="$1"

    [ -n "$dm_name" ] || fatal "Missed DM name."

    local json="$(get_dm_json $dm_name)"

    [ -s "$json" ] && return

    fatal 'Manifest for $dm_name is not found.'
}


get_dm_main_package()
{
    local dm_name="$1"
    local package="$(get_dm_values "$dm_name" "dependencies" | cut -d' ' -f1)"
    [ -n "$package" ] || fatal 'Cannot get package name for $dm_name'
    echo "$package"
}


get_dm_service()
{
    local dm_name="$1"
    local service="$(get_dm_value "$dm_name" "service")"
    [ -n "$service" ] || service="$dm_name"
    echo "$service"
}


is_dm_installed()
{
    local dm_name="$1"

    is_installed $(get_dm_main_package $dm_name)
}


any_dm_installed()
{
    local dm
    for dm in $KNOWN_DMS ; do
        is_installed "$dm" && return 0
    done
    return 1
}


install_dm()
{
    local dm_name="$1"
    check_dm_exists "$dm_name"

    if [ -z "$force" ] && is_dm_installed "$dm_name" ; then
        message "$dm_name is already installed."
        return 0
    fi

    local dependencies="$(get_dm_values "$dm_name" "dependencies")"
    local service="$(get_dm_service "$dm_name")"

    message "Installing $dm_name with dependencies: $dependencies"

    if ! docmd epm install $dependencies ; then
        fatal "Failed to install $dm_name."
    fi

    # Enable the DM so it becomes the active display-manager.service
    # (each DM unit ships Alias=display-manager.service).
    if serv "$service" exists 2>/dev/null ; then
        docmd serv enable "$service"
    else
        warning "Service '$service' for $dm_name is not found, skip enabling."
    fi

    message "$dm_name successfully installed."
}


remove_dm()
{
    local dm_name="$1"
    check_dm_exists "$dm_name"

    if [ -z "$force" ] && ! is_dm_installed "$dm_name" ; then
        message "$dm_name is not installed."
        return 0
    fi

    local dependencies="$(get_dm_values "$dm_name" "dependencies")"

    message "Removing $dm_name with dependencies: $dependencies"

    if ! docmd epm remove $dependencies ; then
        fatal "Failed to remove $dm_name."
    fi

    message "$dm_name successfully removed."
}


ensure_dm()
{
    [ $# -ge 1 ] || return 0

    if any_dm_installed ; then
        message "A display manager is already installed; skip preferred DM setup."
        return 0
    fi

    local dm
    for dm in "$@" ; do
        if [ -s "$CONFIGDIR/desktop-manager.d/$dm.json" ] ; then
            message "No display manager found; installing preferred '$dm'."
            install_dm "$dm"
            return $?
        fi
    done

    warning "No supported display manager manifest found among candidates: $*"
    return 0
}


get_dm_info()
{
    local dm_name="$1"
    local json_flag="$2"

    local installed="$(is_dm_installed "$dm_name" && echo 'true' || echo 'false')"

    if [ -n "$json_flag" ]; then
        local json="$(get_dm_json $dm_name)"
        # "installed" is never the last key in the manifest, keep the trailing comma
        cat "$json" | sed 's/"installed":.*/"installed": '$installed',/g'
        return
    fi

    message "Information for $dm_name:
    Name: $(get_dm_value $dm_name name)
    Version: $(get_dm_value $dm_name version)
    Installed: $installed
    Service: $(get_dm_service $dm_name)
    Description: $(get_dm_value $dm_name description)"
}


list_dms()
{
    local json_flag="$1"
    if [ -z "$json_flag" ]; then
        for dm in $CONFIGDIR/desktop-manager.d/*.json ; do
            basename "$dm" .json || fatal
        done
        return
    fi

    echo '['
    local first=1
    for dm in $CONFIGDIR/desktop-manager.d/*.json ; do
        if [ $first = 1 ] ; then
            first=0
        else
            echo ','
        fi

        dm_name="$(basename $dm .json)" || fatal
        get_dm_info "$dm_name" "$json_flag"

    done
    echo ']'
}


list_installed_dms()
{
    local dm dm_name
    for dm in $CONFIGDIR/desktop-manager.d/*.json ; do
        dm_name="$(basename "$dm" .json)" || fatal
        is_dm_installed "$dm_name" && echo "$dm_name"
    done
}


epm_desktop_manager_help()
{
    message 'Usage: epm desktop manager <command> [--json] [option]'
            get_help HELPCMD $SHAREDIR/epm-desktop-manager
    message '
Examples:
  epm desktop manager install lightdm
  epm desktop manager info greetd
'
}


epm_desktop_manager()
{

    local cmd="$1"
    shift

    local json_flag=''

    case "$1" in
        --json)
            json_flag=1
            shift
            ;;
    esac

    case "$cmd" in
        "-h"|"--help"|"help")        # HELPCMD: help
            epm_desktop_manager_help
            return
            ;;
        install)                     # HELPCMD: <dm_name>   Install a display manager
            check_dm_exists "$1"
            install_dm "$1"
            ;;
        remove)                      # HELPCMD: <dm_name>   Remove a display manager
            check_dm_exists "$1"
            remove_dm "$1"
            ;;
        info)                        # HELPCMD: <dm_name>   Get information about a display manager
            check_dm_exists "$1"
            get_dm_info "$1" $json_flag
            ;;
        list)                        # HELPCMD:             List all available display managers
            list_dms $json_flag
            ;;
        list-installed)              # HELPCMD:             List installed display managers
            list_installed_dms
            ;;
        installed)
            is_dm_installed "$1"
            ;;
        any-installed)
            any_dm_installed
            ;;
        *)
            fatal 'Unknown option $cmd. Run with --help to get help'
            ;;
    esac
}

# File bin/epm-downgrade:



print_apt_preferences()
{
    info "Running with /etc/apt/preferences:"
    cat /etc/apt/preferences
}

__epm_add_alt_apt_downgrade_preferences()
{
    set_sudo
    [ -r /etc/apt/preferences ] && fatal "/etc/apt/preferences already exists, check it and remove."
    sudo_remove_on_exit /etc/apt/preferences
    cat <<EOF | sudocmd tee /etc/apt/preferences >/dev/null || return
Package: *
Pin: release c=classic
Pin-Priority: 1011

Package: *
Pin: release c=addon
Pin-Priority: 1111

Package: *
Pin: release c=main
Pin-Priority: 1211

Package: *
Pin: release c=task
Pin-Priority: 1311
EOF
    [ -n "$verbose" ] && print_apt_preferences
    return 0
}

__epm_add_deb_apt_downgrade_preferences()
{
    set_sudo
    [ -r /etc/apt/preferences ] && fatal "/etc/apt/preferences already exists, check it and remove"
    sudo_remove_on_exit /etc/apt/preferences
    cat <<EOF | sudorun tee /etc/apt/preferences >/dev/null || return
Package: *
Pin: release a=stable
Pin-Priority: 1001

Package: *
Pin: release a=testing
Pin-Priority: 900

Package: *
Pin: release a=unstable
Pin-Priority: 800
EOF
    [ -n "$verbose" ] && print_apt_preferences
    return 0
}

__epm_run_apt_downgrade()
{
    local status=0 cleanup_status=0
    "$@" || status=$?
    sudocmd rm -f /etc/apt/preferences || cleanup_status=$?
    [ "$status" -eq 0 ] || return "$status"
    return "$cleanup_status"
}

__epm_downgrade_to_alt_archive()
{
    local date="$(echo "$1" | cut -d/ -f2)"
    shift
    # normalize date: 2023-01-15 -> 2023/01/15
    local datestr="$(echo "$date" | sed -e 's|-|/|g')"
    echo "$datestr" | grep -qE "^20[0-3][0-9]/[01][0-9]/[0-3][0-9]$" || fatal "use follow date format: 2017/01/31 or 2017-01-31"
    __epm_add_alt_apt_downgrade_preferences || return
    __use_tmp_apt_for_branch archive "$(echo "$DISTRVERSION" | tr '[:upper:]' '[:lower:]')" "$datestr" || return 1
    __epm_run_apt_downgrade epm_upgrade "$@"
}

__epm_downgrade_dnf()
{
    local OPTIONS="$(subst_option non_interactive -y) $(subst_option download_only --downloadonly)"
    if [ -n "$pkg_filenames" ] ; then
        sudocmd $DNFCMD $OPTIONS downgrade $pkg_filenames
    else
        sudocmd $DNFCMD $OPTIONS distro-sync
    fi
}

epm_downgrade()
{
    if [ -n "$exclude" ] ; then
        __epm_exclude_apply || return 1
    fi

    __epm_downgrade_do "$@"
    local _ret=$?

    if [ -n "$exclude" ] ; then
        __epm_exclude_restore
    fi

    return $_ret
}

__epm_downgrade_do()
{
    arg="$1"
    local CMD

    # it is useful for first time running
    update_repo_if_needed

    # if possible, it will put pkg_urls into pkg_files and reconstruct pkg_filenames
    if [ -n "$pkg_urls" ] ; then
        info "Downloading packages assigned to downgrade ..."
        __handle_pkg_urls_to_install
    fi

    info "Running command for downgrade packages"

    case $BASEDISTRNAME in
    alt)
        # apt preferences are not used by dnf
        if [ "$PMTYPE" != "apt-rpm" ] && [ -z "$pkg_files" ] ; then
            case "$arg" in
                archive|archive/*)
                    fatal 'Downgrade to ALT archive is not supported for $PMTYPE'
                    ;;
            esac
            __epm_downgrade_dnf
            return
        fi
        case "$arg" in
            # archive/date/package (simular to install arg)
            archive/*/*)
                shift
                local pkg="$(echo "$arg" | cut -d/ -f3)"
                arg="$(echo "$arg" | cut -d/ -f1-2)"
                __epm_downgrade_to_alt_archive "$arg" "$pkg"
                return
            ;;
            # archive/date, no packages
            archive/*)
                shift
                __epm_downgrade_to_alt_archive "$arg" "$@"
                return
            ;;
            # compatibility: archive date [packages]
            archive)
                arg="archive/$2"
                shift 2
                __epm_downgrade_to_alt_archive "$arg" "$@"
                return
            ;;
        esac
        # pass pkg_filenames too
        if [ -n "$pkg_names" ] ; then
            __epm_add_alt_apt_downgrade_preferences || return
            (pkg_names=$(get_only_installed_packages $pkg_names) __epm_run_apt_downgrade epm_install)
        elif [ -n "$pkg_files" ] ; then
            local pkgs=''
            local i
            for i in $pkg_files ; do
                local pkgname="$(epm print name for package $i)"
                is_installed $pkgname || continue
                pkgs="$pkgs $i"
            done
            (force="$force --oldpackage" epm_install_files $pkgs)
        else
            __epm_add_alt_apt_downgrade_preferences || return
            __epm_run_apt_downgrade epm_upgrade "$@"
        fi
        return
        ;;
    esac

    case $PMTYPE in
    #apt-rpm)
    #    ;;
    apt-dpkg)
        # --force-yes is deprecated in Debian apt, use --allow-* instead
        local apt_force_yes="$force_yes"
        [ "$apt_force_yes" = "--force-yes" ] && apt_force_yes="--allow-unauthenticated --allow-downgrades --allow-change-held-packages"
        local APTOPTIONS="$(subst_option non_interactive -y) $apt_force_yes"
        [ -n "$download_only" ] && APTOPTIONS="$APTOPTIONS -d"
        __epm_add_deb_apt_downgrade_preferences || return
        if [ -n "$pkg_filenames" ] ; then
            __epm_run_apt_downgrade sudocmd apt-get $APTOPTIONS install $pkg_filenames
        else
            __epm_run_apt_downgrade sudocmd apt-get $APTOPTIONS dist-upgrade
        fi
        ;;
    yum-rpm)
        # can do update repobase automagically
        if [ -n "$pkg_filenames" ] ; then
            sudocmd yum downgrade $(subst_option download_only --downloadonly) $pkg_filenames
        else
            sudocmd yum distro-sync $(subst_option download_only --downloadonly)
        fi
        ;;
    dnf-rpm|dnf5-rpm)
        __epm_downgrade_dnf
        ;;
    urpm-rpm)
        assure_exists urpm-reposync urpm-tools
        sudocmd urpm-reposync -v
        ;;
    *)
        fatal 'Have no suitable command for $PMTYPE in epm_downgrade()'
        ;;
    esac
}

# File bin/epm-Downgrade:


epm_Downgrade()
{
    epm_update
    epm_downgrade "$@"
}

# File bin/epm-download:

alt_base_dist_url="http://ftp.basealt.ru/pub/distributions"

__use_url_install()
{
    # force download if wildcard is used
    echo "$pkg_urls" | grep -q "[?*]" && return 1

    # force download if repack is asked
    [ -n "$repack" ] && return 1

    # install of remote files has a side affect
    # (more fresh package from a repo can be installed instead of the file)
    #case $DISTRNAME in
    #    "ALTLinux")
    #        # do not support https yet
    #        echo "$pkg_urls" | grep -q "https://" && return 1
    #        pkg_names="$pkg_names $pkg_urls"
    #        return 0
    #        ;;
    #esac

    case $PMTYPE in
        #apt-rpm)
        #    pkg_names="$pkg_names $pkg_urls"
        #    ;;
        #deepsolver-rpm)
        #    pkg_names="$pkg_names $pkg_urls"
        #    ;;
        #urpm-rpm)
        #    pkg_names="$pkg_names $pkg_urls"
        #    ;;
        # pacman: download via eget (IPFS support), pacman -U <URL> downloads .sig
        # and requires the vendor key (SigLevel = Required for remote files)
        yum-rpm|dnf-rpm|dnf5-rpm)
            true
            ;;
        #zypper-rpm)
        #    pkg_names="$pkg_names $pkg_urls"
        #    ;;
        *)
            return 1
            ;;
    esac
    [ -n "$pkg_names" ] && pkg_names="$pkg_names $pkg_urls" || pkg_names="$pkg_urls"
    return 0
}

__check_if_wildcard_downloading()
{
    mask="$(basename "$1")"
    is_wildcard "$mask" || return 1
    # skip ? as param
    echo "$mask" | grep -E -q '\?.*=' && return 1

    local fn
    fn="$(docmd eget --list "$url" | xargs -n1 basename 2>/dev/null)"
    # just return if there is no answer
    [ -n "$fn" ] || return 0

    local wf="$(epm print shortname from filename $fn | wc -l)"
    local ws="$(epm print shortname from filename $fn | sort -u | wc -l)"
    # not the same package of various versions
    [ "$wf" = "$ws" ]
}

__download_pkg_urls()
{
    local url
    [ -z "$pkg_urls" ] && return
    for url in $pkg_urls ; do
        local tmppkg
        tmppkg="$(mktemp -d --tmpdir=$BIGTMPDIR)" || fatal
        remove_on_exit $tmppkg
        chmod $verbose a+rX $tmppkg
        cd $tmppkg || fatal

        local latest='--latest'
        __check_if_wildcard_downloading "$url" && latest=''

        # download packages
        if docmd eget --tries 3 $latest "$url" ; then
            # drop wget side-effect log files (wget creates wget-log, wget-log.1, ... on SIGHUP)
            rm -fv wget-log wget-log.* 2>/dev/null
            local i
            for i in * ; do
                [ "$i" = "*" ] && warning 'Incorrect true status from eget. No saved files from download $url, ignoring' && continue
                [ -s "$tmppkg/$i" ] || continue
                chmod $verbose a+r "$tmppkg/$i"
                local si="$(echo "$i" | sed -e 's| |-|g')"
                if [ "$si" != "$i" ] ; then
                    info "Space detected in the downloaded file '$i', removing spaces ..."
                    mv -v "$tmppkg/$i" "$tmppkg/$si"
                    i="$si"
                fi
                si="$(echo "$i" | sed -e 's|\?.*||g')"
                if [ "$si" != "$i" ] ; then
                    info "Arg sign ? detected in the downloaded file '$i', removing args from filename ..."
                    mv -v "$tmppkg/$i" "$tmppkg/$si"
                    i="$si"
                fi
                [ -n "$pkg_files" ] && pkg_files="$pkg_files $tmppkg/$i" || pkg_files="$tmppkg/$i"
                [ -n "$pkg_urls_downloaded" ] && pkg_urls_downloaded="$pkg_urls_downloaded $url" || pkg_urls_downloaded="$url"
            done
        else
            warning "Failed to download $url, ignoring"
        fi
        cd - >/dev/null
    done
    # reconstruct
    pkg_filenames=$(strip_spaces "$pkg_files $pkg_names")
}

__handle_pkg_urls_to_install()
{
    #[ -n "$pkg_urls" ] || return

    # FIXME: check type of pkg_urls separately?
    if [ "$(get_package_type "$pkg_urls")" != $PKGFORMAT ] || ! __use_url_install ; then
        # use workaround with eget: download and put in pkg_files
        __download_pkg_urls
    fi

    pkg_urls=
}

__handle_pkg_urls_to_checking()
{
    #[ -n "$pkg_urls" ] || return

    # use workaround with eget: download and put in pkg_files
    __download_pkg_urls

    pkg_urls=
}


__epm_get_altpkg_url()
{
    info "TODO: https://packages.altlinux.org/api/branches"
    local arch=$(paoapi packages/$1 | get_pao_var arch)
    # FIXME: arch can be list
    [ "$arch" = "noarch" ] || arch=$(arch)
    # HACK: filename can be list
    local filename=$(paoapi packages/$1 | get_pao_var filename | grep $arch)
    [ -n "$filename" ] || fatal "Can't get filename"
    # fixme: get from /branches
    local dv=$DISTRNAME/$DISTRVERSION/branch
    [ "$DISTRVERSION" = "Sisyphus" ] && dv=$DISTRNAME/$DISTRVERSION
    echo "$alt_base_dist_url/$dv/$arch/RPMS.classic/$filename"
}

__epm_print_url_alt()
{
    local url="$1"
    echo "$url"
    echo "$url" | sed -e "s|$alt_base_dist_url/$DISTRNAME|http://mirror.yandex.ru/altlinux|g"
    echo "$url" | sed -e "s|$alt_base_dist_url/$DISTRNAME|http://download.etersoft.ru/pub/ALTLinux|g"
}

__epm_print_url_alt_check()
{
    local pkg=$1
    shift
    local tm
    tm="$(mktemp)" || fatal
    remove_on_exit $tm
    quiet=1
    local buildtime=$(paoapi packages/$pkg | get_pao_var buildtime)
    echo
    message 'Latest release:' $(paoapi packages/$pkg | get_pao_var sourcepackage) $buildtime
    __epm_print_url_alt "$1" | while read url ; do
        eget --get-response $url >$tm || { echo "$url: missed" ; continue ; }
        local http=$(cat $tm | grep "^HTTP" | sed -e "s|\r||g")
        local lastdate=$(cat $tm | grep "^Last-Modified:" | sed -e "s|\r||g")
        local size=$(cat $tm | grep "^Content-Length:" | sed -e "s|^Content-Length: ||g"  | sed -e "s|\r||g")
        echo "$url ($http $lastdate) $(message "Size:") $size"
    done
    rm -f $tm
}

__epm_alt_get_package_url()
{
    #sudocmd apt-get install -y --print-uris --reinstall "$pkg" | cut -f1 -d " " | grep ".rpm'$" | sed -e "s|^'||" -e "s|'$||"
    sudocmd apt-get $__EPM_APT_REPO_OPTIONS -y --print-uris "$@" | grep -E -o -e "(https?|ftp)://[^']+"
}


__epm_alt_download_to_cache()
{
    if [ -n "$print_url" ] ; then
        __epm_alt_get_package_url "$@"
        exit
    fi

    local urls="$(__epm_alt_get_package_url "$@")" || fatal "Can't get URL"
    [ -z "$urls" ] && return #fatal "Can't get URL"

    # TODO: drop privilegies
    sudocmd_eget --output-dir /var/cache/apt/archives --continue $urls
}

__epm_download_alt_tasks()
{
    local task_numbers=""
    local arg
    for arg in "$@" ; do
        local tn="$(get_tasknumber_from_arg "$arg")"
        [ -n "$tn" ] && task_numbers="$task_numbers $tn"
    done

    local installlist="$(get_task_packages $*)"
    installlist="$(estrlist reg_exclude ".*-devel .*-devel-static .*-checkinstall .*-debuginfo" "$installlist")"
    [ -n "$verbose" ] && info 'Packages from task(s): $installlist'

    # task repos have no rpm-md, so download rpm files directly
    if [ "$PMTYPE" != "apt-rpm" ] ; then
        __epm_download_alt_task_files "$installlist" "$@"
        docmd cp $task_files .
        return
    fi

    __use_tmp_apt_for_tasks $task_numbers || return 1
    [ -n "$verbose" ] && cat "$__EPM_APT_TMPDIR/sources.list"
    epm_download $installlist
}

__epm_download_alt()
{
    local pkg
    if [ "$1" = "--check" ] ; then
        local checkflag="$1"
        shift
    fi

    if [ -z "$*" ] ; then
        fatal "Missed package name"
    fi


    info "Cleaning apt cache for correct result ..."
    epm --quiet clean

startwith_inlist()
{
    local str="$1"
    shift
    local i
    for i in "$@" ; do
        startwith "$str" "$i" && return
    done
    return 1
}

    # Split packages: --reinstall only works for already installed packages
    separate_installed "$@"

    local urls=""
    [ -n "$pkg_noninstalled" ] && urls="$(__epm_alt_get_package_url install $pkg_noninstalled)"
    [ -n "$pkg_installed" ] && urls="$urls $(__epm_alt_get_package_url install --reinstall $pkg_installed)"
    [ -z "$urls" ] && return 1
    local url
    for url in $urls ; do
        startwith_inlist "$(basename "$url")" "$@" || continue
        [ -n "$print_url" ] && echo "$url" && continue
        # TODO: download together
        docmd eget "$url"
    done
    return

    # old code:
    for pkg in "$@" ; do
        local url=$(__epm_get_altpkg_url $pkg)
        [ -n "$url" ] || warning "Can't get URL for $pkg"
        if [ -n "$checkflag" ] ; then
            __epm_print_url_alt_check "$pkg" "$url"
        else
            docmd eget $url || return
        fi
    done
}

epm_download()
{
    local CMD

    case "$BASEDISTRNAME" in
        "alt")
            if is_taskarg "$@" ; then
                __epm_download_alt_tasks "$@"
                return
            fi
            if [ "$PMTYPE" = "apt-rpm" ] ; then
                __epm_download_alt $*
                return
            fi
            ;;
    esac

    case $PMTYPE in
    apt-dpkg)
        if [ -n "$print_url" ] ; then
            docmd apt-get download --print-uris $* | cut -f1 -d " " | grep ".deb'$" | sed -e "s|^'||" -e "s|'$||"
            return
        fi
        docmd apt-get download $*
        ;;
    dnf-rpm|dnf5-rpm)
        sudocmd $DNFCMD $__EPM_DNF_REPO_OPTIONS download $print_url $*
        ;;
    aptcyg)
        sudocmd apt-cyg download $*
        ;;
    packagekit)
        docmd pkcon download $*
        ;;
    yum-rpm)
        # TODO: check yum install --downloadonly --downloaddir=/tmp <package-name>
        assure_exists yumdownloader yum-utils
        sudocmd yumdownloader $*
        ;;
    urpm-rpm)
        sudocmd urpmi --no-install $URPMOPTIONS $@
        ;;
    tce)
        sudocmd tce-load -w $*
        ;;
    opkg)
        docmd opkg $*
        ;;
    eopkg)
        docmd eopkg fetch $*
        ;;
    stplr)
        sudocmd stplr build --package "$*"
        ;;
    pisi)
        docmd pisi fetch $*
        ;;
    homebrew)
        docmd brew fetch $*
        ;;
    *)
        fatal 'Have no suitable command for $PMTYPE in epm_download()'
        ;;
    esac
}

# File bin/epm-epm_install:



EPM_KORINF_REPO_URL="https://updates.etersoft.ru/pub/Korinf"

__epm_korinf_site_mask() {
    local MASK="$1"
    local archprefix=""
    # short hack to install needed package
    rhas "$MASK" "[-_]" || MASK="${MASK}[-_][0-9]"
    # set arch for Korinf compatibility
    [ "$SYSTEMARCH" = "x86_64" ] && archprefix="x86_64/"
    local URL="$EPM_KORINF_REPO_URL/$archprefix$DISTRNAME/$DISTRVERSION"
    if ! docmd eget --check-url "$URL" ; then
        tURL="$EPM_KORINF_REPO_URL/$archprefix$BASEDISTRNAME/$DISTRREPONAME"
        info "Can't access to $URL, trying get by base distro name ..."
        docmd eget --check-url "$tURL" && URL="$tURL"
    fi
    # do not hang forever on a stalled connection
    docmd eget --timeout 20 --read-timeout 60 --list --latest "$URL/$MASK*.$PKGFORMAT"
}

__epm_korinf_list() {
    local MASK="$1"
    MASK="$(__epm_korinf_site_mask "$MASK")"
    showcmd eget --list "$MASK"
    eget --list "$MASK" | sort
}


__epm_korinf_install() {

    local pkg pkgurl
    local pkg_urls=''
    for pkgurl in $* ; do
        pkg="$(__epm_korinf_site_mask "$pkgurl")"
        if [ -z "$pkg" ] ; then
            warning "Can't get package url for $pkgurl, skipping"
            continue
        fi
        [ -n "$pkg_urls" ] && pkg_urls="$pkg_urls $pkg" || pkg_urls="$pkg"
    done
    [ -n "$pkg_urls" ] || fatal "No packages found in $EPM_KORINF_REPO_URL"
    # due Error: Can't use epm call from the piped script
    #epm install $(__epm_korinf_site_mask "$PACKAGE")
    pkg_names='' pkg_files='' epm_install
}

__epm_korinf_install_eepm()
{

    if [ "$BASEDISTRNAME" = "alt" ] && [ "$DISTRVERSION" != "Sisyphus" ] && [ "$EPMMODE" = "package" ] ; then
        info "Checking eepm package status ..."
        if epm status --original eepm ; then
            warning 'Using external (Korinf) repo is forbidden for stable ALT branch $DISTRVERSION.'
            info "Check https://bugzilla.altlinux.org/44314 for reasons."
            info "You can install eepm package from Korinf manually, check instruction at https://eepm.ru"
            info
            info "Trying update eepm from the stable ALT $DISTRVERSION repository ..."
            docmd epm install eepm
            return
        fi
    fi

    # enable interactive for install eepm from console
    if inputisatty && [ "$EPMMODE" != "pipe" ] ; then
        [ -n "$non_interactive" ] || interactive="--interactive"
    else
        [ -n "$interactive" ] || non_interactive="--auto"
    fi

    # TODO: installing via task
    # as now, can't install one package from task
    if false && [ "$BASEDISTRNAME" = "alt" ] && [ -z "$direct" ] ; then
        local task="$(fetch_url https://eepm.ru/vendor/alt/task)"
        if [ -n "$task" ] ; then
            docmd epm install $task:eepm
            return
        else
            info "Can't get actual task for ALT, fallback to Korinf"
        fi
    fi

    pkg_list="eepm"
    # preserve already installed eepm-*
    for i in repack play full command-not-found ; do
       is_installed eepm-$i && pkg_list="$pkg_list eepm-$i"
    done

    # enable scripts to resolve dependencies with apt
    scripts='--scripts' __epm_korinf_install $pkg_list
}

epm_epm_install_help()
{
    message "epm ei [URL] [packages] - install packages from EPM based Korinf repository"
            get_help HELPCMD $SHAREDIR/epm-epm_install
    message '

Default Korinf repository: $EPM_KORINF_REPO_URL

Examples:
  epm ei [epm|eepm]                 - install latest eepm (default action)
  epm ei <package1> [<package2>...] - install package(s) from default Korinf repo
  epm ei http://someurl.ru <package>- install package(s) from a repo defined by URL
  epm ei --list <package mask>      - list available packages by mask
'
}


epm_epm_install()
{
    if is_url "$1" ; then
        EPM_KORINF_REPO_URL="$1"
        info "Using $EPM_KORINF_REPO_URL repo ..."
        shift
    fi

    case "$1" in
        ""|epm|eepm)
            # install epm by default
            __epm_korinf_install_eepm
            return
            ;;
        -h|--help)                     # HELPCMD: help
            epm_epm_install_help
            return
            ;;
        --list)                        # HELPCMD: list only packages
            shift
            __epm_korinf_list "$1"
            return
            ;;
    esac

    __epm_korinf_install "$@"
}

# File bin/epm-filelist:


__alt_local_content_filelist()
{

    local pkg="$1"
    assure_alt_contents_index
    update_repo_if_needed
    local CI="$(cat $ALT_CONTENTS_INDEX_LIST)"

    # TODO: safe way to use less or bat
    #local OUTCMD="less"
    #[ -n "$USETTY" ] || OUTCMD="cat"
    OUTCMD="cat"

    {
        [ -n "$USETTY" ] && info 'Search in $CI for $pkg...'
        ercat $quiet $CI | grep -h -P -- ".*\t$pkg$" | sed -e "s|\(.*\)\t\(.*\)|\1|g"
    } | $OUTCMD
}

__deb_local_content_filelist()
{
    showcmd "apt-file list $1 | grep '^$1: ' | sed -e 's|$1: ||g'"
    a='' apt-file list "$1" | grep "^$1: " | sed -e "s|$1: ||g"
}


__epm_filelist_remote()
{
    [ -z "$*" ] && return

    case $BASEDISTRNAME in
        alt)
            # TODO: use RESTful interface to prometeus? See ALT bug #29496
            docmd_foreach __alt_local_content_filelist "$@"
            return
            ;;
    esac

    case $PMTYPE in
        apt-dpkg)
            try_assure_exists apt-file || return
            if sudo_allowed ; then
                sudocmd apt-file update
            else
                info "sudo requires a password, skip apt-file update"
            fi
            docmd_foreach __deb_local_content_filelist "$@"
            ;;
        packagekit)
            docmd pkcon get-files "$@"
            ;;
        yum-rpm)
            assure_exists yum-utils
            docmd repoquery -q -l "$@"
            ;;
        pacman)
            docmd pacman -Flq "$@"
            return
            ;;
        yay)
            docmd yay -Slq aur
            return
            ;;
        dnf-rpm|dnf5-rpm)
            assure_exists dnf-plugins-core
            docmd $DNFCMD repoquery -l "$@"
            ;;
        *)
            fatal "Query filelist for non installed packages is not implemented yet."
            ;;
    esac
}

__epm_filelist_file()
{
    local CMD

    [ -z "$*" ] && return

    # TODO: allow a new packages
    case $(get_package_type $1) in
        rpm)
            assure_exists rpm
            CMD="rpm -qlp"
            ;;
        deb)
            assure_exists dpkg
            CMD="dpkg --contents"
            ;;
        eopkg)
            assure_exists eopkg
            CMD="eopkg --files info"
            ;;
        pacman)
            assure_exists tar
            CMD="tar -tf"
            ;;
        pisi)
            assure_exists pisi
            CMD="pisi --files info"
            ;;
        *)
            fatal 'Have no suitable query command for $PMTYPE'
            ;;
    esac

    # TODO: add less
    docmd $CMD $@
}

__epm_filelist_name()
{
    local CMD

    [ -z "$*" ] && return

    warmup_lowbase

    case $PMTYPE in
        *-rpm)
            CMD="rpm -ql"
            ;;
        *-dpkg)
            CMD="dpkg -L"
            ;;
        packagekit)
            CMD="pkcon get-files"
            ;;
        android)
            CMD="pm list packages -f"
            ;;
        termux-pkg)
            CMD="pkg files"
            ;;
        conary)
            CMD="conary query --ls"
            ;;
        pacman)
            CMD="pacman -Qlq"
            #docmd pacman -Ql $@ | sed -e "s|.* ||g"
            #return
            ;;
        emerge)
            assure_exists equery
            CMD="equery files"
            ;;
        homebrew)
            CMD="brew list"
            ;;
        pkgng)
            CMD="pkg info -l"
            ;;
        redox-pkg)
            CMD="pkg list"
            ;;
        opkg)
            CMD="opkg files"
            ;;
        apk)
            docmd apk manifest $@ | sed -e 's|^sha1.* |/|'
            return
            ;;
        eopkg)
            docmd eopkg --files -s info $@ | grep "^/"
            return
            ;;
        pisi)
            docmd pisi --files -s info $@ | grep "^/"
            return
            ;;
        xbps)
            CMD="xbps-query -f"
            ;;
        aptcyg)
            docmd apt-cyg listfiles $@ | sed -e "s|^|/|g"
            return
            ;;
        slackpkg)
            is_installed $@ || fatal "Query filelist for non installed packages is not implemented yet"
            docmd awk 'BEGIN{desk=1}{if(/^FILE LIST:$/){desk=0} else if (desk==0) {print}}' /var/log/packages/${pkg_filenames}*
            return
            ;;
        *)
            fatal 'Have no suitable query command for $PMTYPE'
            ;;
    esac

    # TODO: add less or bat (for any output in the function)
    docmd $CMD $@ && return
    # TODO: may be we need check is installed before prev. line?
    is_installed $@ || __epm_filelist_remote $@
}


epm_filelist()
{
    [ -n "$pkg_filenames" ] || fatal "Filelist: package name is missed"


    __epm_filelist_file $pkg_files || return
    # shellcheck disable=SC2046
    __epm_filelist_name $(print_name $pkg_names) || return

}

# File bin/epm-full_upgrade:

epm_full_upgrade_help()
{
            get_help HELPCMD $SHAREDIR/epm-full_upgrade
    message '
You can run with --interactive if you can skip some steps interactively.
Also you can comment out full_upgrade parts in /etc/eepm/eepm.conf config.
Examples:
  epm full-upgrade [--auto]
  epm full-upgrade [--interactive]
  epm full-upgrade --no-flatpak
'
}


epm_full_upgrade()
{
    local orig_args="$*"
    local epm_version_before epm_version_after

    while [ -n "$1" ] ; do
        case "$1" in
            "-h"|"--help"|"help")      # HELPCMD: help
                epm_full_upgrade_help
                return
                ;;
            "--interactive")           # HELPCMD: ask before every step
                ;;
            "--ipfs")                  # HELPCMD: use IPFS for epm play
                ipfs='--ipfs'
                ;;
            "--no-epm-play")           # HELPCMD: skip epm play during full upgrade
                full_upgrade_no_epm_play=1
                ;;
            "--no-flatpak")           # HELPCMD: skip flatpak update during full upgrade
                full_upgrade_no_flatpak=1
                ;;
            "--no-snap")           # HELPCMD: skip snap update during full upgrade
                full_upgrade_no_snap=1
                ;;
            "--no-stplr")          # HELPCMD: skip stplr update during full upgrade
                full_upgrade_no_stplr=1
                ;;
            "--no-kernel-update")  # HELPCMD: skip kernel update during full upgrade
                full_upgrade_no_kernel_update=1
                ;;
            "--no-clean")          # HELPCMD: no clean after upgrade
                full_upgrade_no_clean=1
                ;;
            "--no-epm-update-check")          # HELPCMD: skip checking for epm updates during full upgrade
                full_upgrade_no_epm_update_check=1
                ;;
        esac
        shift
    done

confirm_action()
{
    [ -n "$interactive" ] || return 0
    confirm_yes "$1"
}

    atomic=
    [ "$FULLDISTRNAME" = "ALT Atomic" ] && atomic=1
    if [ -n "$atomic" ] ; then
        full_upgrade_no_update=1
        full_upgrade_no_upgrade=1
        full_upgrade_no_kernel_update=1
    fi

    confirm_action "Update repository info? [Y/n]" || full_upgrade_no_update=1
    if [ -z "$full_upgrade_no_update" ] ; then
        [ -n "$quiet" ] || echo
        docmd epm update || fatal "repository updating is failed."
    fi

    confirm_action "Do upgrade epm? [Y/n]" || full_upgrade_no_epm_update_check=1
    if [ -z "$full_upgrade_no_epm_update_check" ] ; then
        if [ "$BASEDISTRNAME" = "alt" ] && epm status --original eepm ; then
            info "Checking for new eepm package in the repo..."
            epm_version_before=$(epmq eepm 2>/dev/null)
            docmd epm $dryrun install eepm
            epm_version_after=$(epmq eepm 2>/dev/null)
            if [ "$epm_version_before" != "$epm_version_after" ] ; then
                info "An update for epm has been found, restarting epm full-upgrade..."
                exec $PROGDIR/$PROGNAME full-upgrade $orig_args
                exit 0
            else
                info "epm is up to date ($epm_version_before)"
            fi
        else
            if __check_for_epm_version ; then
                epm_version_before=$(epm --short --version 2>/dev/null)
                docmd epm ei || fatal "Failed to update epm"
                epm_version_after=$(epm --short --version 2>/dev/null)
                if [ -n "$epm_version_after" ] && [ "$epm_version_before" != "$epm_version_after" ] ; then
                    info "An update for epm has been installed, restarting epm full-upgrade..."
                    exec $PROGDIR/$PROGNAME full-upgrade $orig_args
                    exit 0
                fi
                info "epm update did not change the installed version ($epm_version_before); continuing full-upgrade."
            fi
        fi
    fi

    confirm_action "Do upgrade installed packages? [Y/n]" || full_upgrade_no_upgrade=1
    if [ -z "$full_upgrade_no_upgrade" ] ; then
        [ -n "$quiet" ] || echo
        docmd epm $dryrun upgrade || fatal "upgrading of the system is failed."
    fi

    confirm_action "Upgrade kernel and kernel modules? [Y/n]" || full_upgrade_no_kernel_update=1
    if [ -z "$full_upgrade_no_kernel_update" ] ; then
        [ -n "$quiet" ] || echo
        docmd epm $dryrun update-kernel || fatal "updating of the kernel is failed."
        #docmd epm $dryrun remove-old-kernel || fatal "removing old kernel is failed."
    fi

    # disable epm play --update for non ALT Systems
    #[ "$BASEDISTRNAME" = "alt" ] || full_upgrade_no_epm_play=1


    confirm_action "Upgrade packages installed via epm play? [Y/n]" || full_upgrade_no_epm_play=1
    if [ -z "$full_upgrade_no_epm_play" ] ; then
        [ -n "$quiet" ] || echo
        # --force is passed to epm play via EPM_OPTIONS
        docmd epm $dryrun play $ipfs --update all #|| fatal "updating of applications installed via epm play is failed."
    fi


    if is_command flatpak && [ -n "$(flatpak list 2>/dev/null)" ] ; then
        confirm_action "Upgrade installed flatpak packages? [Y/n]" || full_upgrade_no_flatpak=1
        if [ -z "$full_upgrade_no_flatpak" ] ; then
            [ -n "$quiet" ] || echo
            docmd flatpak update $(subst_option non_interactive --assumeyes) $(subst_option dryrun --no-deploy)
        fi
    fi


    if is_command snap && serv snapd exists && serv snapd status >/dev/null ; then
        confirm_action "Upgrade installed snap packages? [Y/n]" || full_upgrade_no_snap=1
        if [ -z "$full_upgrade_no_snap" ] ; then
            [ -n "$quiet" ] || echo
            sudocmd snap refresh $(subst_option dryrun --list)
        fi
    fi


    if is_command stplr ; then
        confirm_action "Upgrade installed stplr packages? [Y/n]" || full_upgrade_no_stplr=1
        if [ -z "$full_upgrade_no_stplr" ] ; then
            [ -n "$quiet" ] || echo
            sudocmd stplr upgrade
        fi
    fi


    if [ "$FULLDISTRNAME" = "ALT Atomic" ] ; then
        confirm_action "Update system image? [Y/n]" || full_upgrade_no_atomic_image_update=1
        if [ -z "$full_upgrade_no_atomic_image_update" ] ; then
            [ -n "$quiet" ] || echo
            sudocmd apm system image update
        fi
    fi


    confirm_action "Do epm clean? [Y/n]" || full_upgrade_no_clean=1
    if [ -z "$full_upgrade_no_clean" ] ; then
        [ -n "$quiet" ] || echo
        docmd epm $dryrun clean
    fi
}

# File bin/epm-hedgehog:


epm_hedgehog()
{
	local figlet docmd
	epm assure figlet && figlet="figlet"

	[ -n "$verbose" ] && docmd="docmd"
	[ -n "$figlet" ] && $docmd $figlet "EPM"

	cat <<'EOF'
       ..::::::::.
      :::::::::::::
     /. `:::::::::::
    o__,_::::::::::'
   ~                  ~
EOF

	echo
	echo 'Ёжик вышел из тумана. Пакеты доставлены.'
}

# File bin/epm-history:

EHOG='\(apt-get\|rpm\)'
JCHAN='-t apt-get -t rpm -t apm'

__alt_epm_history_journal()
{
    a= journalctl $JCHAN
}

__alt_epm_history_uniq()
{
    __alt_epm_history_journal | grep "$EHOG\[[0-9][0-9]*\]:" | sed -e "s@.*$EHOG\[\([0-9][0-9]*\)\]: .*@\2@" | uniq | tac
}

__alt_epm_history_select()
{
    local pid="$1"
    local verb="$2"
    __alt_epm_history_journal | grep "$EHOG\[$pid\]: .*$verb" | sed -e "s@.*$EHOG\[[0-9][0-9]*\]: @@" | cut -d" " -f 1
}

_alt_epm_history_date()
{
    local pid="$1"
    __alt_epm_history_journal | grep "$EHOG\[$pid\]: " | head -n1 | cut -d" " -f 1-3,5 | sed -e 's|:$||'
}

_alt_epm_history_print_group()
{
    local i

    if [ -n "$2" ] ; then
        echo
        echo "$1 session:"
        shift
    else
        return
    fi

    for i in $* ; do
        echo "    $i"
    done
}


__alt_epm_history_removed()
{
    message "Removed packages history:"
    __alt_epm_history_uniq | while read pid ; do
        date="$(_alt_epm_history_date $pid)"
        removed="$(epm print shortname for $(__alt_epm_history_select $pid "removed") )"
        installed="$(epm print shortname for $(__alt_epm_history_select $pid "installed") )"
        _alt_epm_history_print_group "$date" $(estrlist exclude "$installed" "$removed")
    done
}

__alt_epm_history_installed()
{
    message "Installed packages history:"
    __alt_epm_history_uniq | while read pid ; do
        date="$(_alt_epm_history_date $pid)"
        #epm print shortname for $(__alt_epm_history_select $pid "installed") | sed -e "s|^|    |"
        removed="$(epm print shortname for $(__alt_epm_history_select $pid "removed") )"
        installed="$(epm print shortname for $(__alt_epm_history_select $pid "installed") )"
        _alt_epm_history_print_group "$date" $(estrlist exclude "$removed" "$installed")
    done
}

__alt_epm_history_updated()
{
    message "Updated packages history:"
    __alt_epm_history_uniq | while read pid ; do
        date="$(_alt_epm_history_date $pid)"
        #epm print shortname for $(__alt_epm_history_select $pid "installed") | sed -e "s|^|    |"
        removed="$(epm print shortname for $(__alt_epm_history_select $pid "removed") )"
        installed="$(epm print shortname for $(__alt_epm_history_select $pid "installed") )"
        _alt_epm_history_print_group "$date" $(estrlist intersection "$removed" "$installed")
    done
}

epm_history_help()
{
    message "package management history"
            get_help HELPCMD $SHAREDIR/epm-history
    message '
Examples:
  epm history
  epm history --removed
'
}


epm_history()
{
local option="$1"

if [ $PMTYPE = "apt-rpm" ] || [ $PMTYPE = "apm-rpm" ] ; then
    case "$option" in
        "-h"|"--help"|"help")      # HELPCMD: help
            epm_history_help
            return
            ;;
        --installed)               # HELPCMD: print only new installed packages
            __alt_epm_history_installed
            return
            ;;
        --removed)                 # HELPCMD: print only removed packages
            __alt_epm_history_removed
            return
            ;;
        --updated)                 # HELPCMD: print only updated packages
            __alt_epm_history_updated
            return
            ;;
        --list)                    # HELPCMD: (or empty) print all history entries
            docmd journalctl $JCHAN
            return
            ;;
        "")
            ;;
        *)
            fatal 'Unknown option $option. Use epm history --help to get help.'
    esac
fi

case "$PMTYPE:$option" in
    *:-h|*:--help|*:help)
        epm_history_help
        return
        ;;
    dnf-rpm:--list|dnf5-rpm:--list)
        shift
        ;;
    dnf-rpm:-*|dnf5-rpm:-*)
        fatal 'Option $option is not supported for $PMTYPE'
        ;;
esac

[ -z "$*" ] || fatal "No arguments are allowed here"

case $PMTYPE in
    apt-rpm)
        docmd journalctl $JCHAN -r
        ;;
    apt-dpkg)
        docmd cat /var/log/dpkg.log
        ;;
    dnf-rpm)
        sudocmd $DNFCMD history
        ;;
    dnf5-rpm)
        sudocmd $DNFCMD history list
        ;;
    eopkg)
        sudocmd eopkg history
        ;;
    pisi)
        docmd pisi history
        ;;
    zypper-rpm)
        docmd cat /var/log/zypp/history
        ;;
    pacman)
        docmd cat /var/log/pacman.log
        ;;
    emerge)
        docmd cat /var/log/portage
        ;;
    *)
        fatal 'Have no suitable command for $PMTYPE in epm_history()'
        ;;
esac

}

# File bin/epm-info:


epm_info_help()
{
    message 'epm info - print package information
Usage: epm info [options] <package>'
    echo ''
    echog 'Options:'
    get_help HELPOPT $SHAREDIR/epm-info
    echo ''
    echog 'Without options prints general package information.'
    echog 'If a file path is given, shows info for the package owning that file.'
}

__epm_info_rpm_low()
{
    if [ -n "$pkg_files" ] ; then
        docmd rpm -qip $pkg_files
    fi
    [ -z "$pkg_names" ] && return
    is_installed $pkg_names && docmd rpm -qi $pkg_names && return
}

__epm_info_by_pkgtype()
{
    [ -n "$pkg_files" ] || return 1

    case $(get_package_type $pkg_files) in
        rpm)
            __epm_info_rpm_low && return
            ;;
        deb)
            docmd dpkg -I $pkg_files
            ;;
        *)
            return 1
            ;;
    esac
}

__epm_info_by_pmtype()
{
case $PMTYPE in
    apt-dpkg)
        if [ -n "$pkg_files" ] ; then
            docmd dpkg -I $pkg_files
        fi
        [ -z "$pkg_names" ] && return
        is_installed $pkg_names && docmd dpkg -p $pkg_names && return
        set_aptcache
        docmd $APTCACHE show $pkg_names
        ;;
    apm-rpm)
        if [ -n "$direct" ] ; then
            __epm_info_rpm_low && return
        fi
        docmd apm system info $full $pkg_names
        ;;
    aptitude-dpkg)
        if [ -n "$pkg_files" ] ; then
            docmd dpkg -I $pkg_files
        fi
        [ -z "$pkg_names" ] && return
        docmd aptitude show $pkg_names
        ;;
    *-rpm)
        __epm_info_rpm_low && return
        case $PMTYPE in
            apt-rpm)
                local APTCACHEOUT
            set_aptcache
            APTCACHEOUT="$(docmd $APTCACHE show $pkg_names)" || return
            echo "$APTCACHEOUT" | awk 'BEGIN{desk=1}{if(/^Changelog:$/){desk=0} else if (desk==1) {print}}'
                ;;
            packagekit)
                docmd pkcon get-details $pkg_names
                ;;
            yum-rpm)
                docmd yum info $pkg_names
                ;;
            urpmi-rpm)
                docmd urpmq -i $pkg_names
                ;;
            dnf-rpm|dnf5-rpm)
                docmd $DNFCMD info $pkg_names
                ;;
            zypper-rpm)
                docmd zypper info $pkg_names
                ;;
            *)
                warning "Unknown command for $PMTYPE"
                ;;
        esac
        ;;
    packagekit)
        # TODO: get-details-local
        docmd pkcon get-details $pkg_names
        ;;
    pacman)
        is_installed $pkg_names && docmd pacman -Qi $pkg_names && return
        docmd pacman -Si $pkg_names
        ;;
    aura)
        is_installed $pkg_names && docmd pacman -Qi $pkg_names && return
        docmd aura -Ai $pkg_names
        ;;
    npackd)
        # FIXME: --version=
        docmd npackdcl info --package=$pkg_names
        ;;
    conary)
        is_installed $pkg_names && docmd conary query $pkg_names --info && return
        docmd conary repquery $pkg_names --info
        ;;
    emerge)
        assure_exists equery
        docmd equery meta $pkg_names
        docmd equery which $pkg_names
        docmd equery uses $pkg_names
        docmd equery size $pkg_names
        ;;
    slackpkg)
        docmd /usr/sbin/slackpkg info $pkg_names
        ;;
    opkg)
        docmd opkg info $pkg_names
        ;;
    apk)
        docmd apk info $pkg_names
        ;;
    pkgng)
        docmd pkg info $pkg_names
        ;;
    xbps)
        docmd xbps-query --show $pkg_names
        ;;
    homebrew)
        docmd brew info $pkg_names
        ;;
    aptcyg)
        docmd apt-cyg show $pkg_names
        ;;
    eopkg)
        docmd eopkg info $pkg_files $pkg_names
        ;;
    stplr)
        docmd stplr info $pkg_names
        ;;
    pisi)
        docmd pisi info $pkg_files $pkg_names
        ;;
    appget)
        docmd appget view $pkg_names
        ;;
    winget)
        docmd winget show $pkg_names
        ;;
    termux-pkg)
        docmd pkg show $pkg_names
        ;;
    *)
        fatal 'Have no suitable command for $PMTYPE in epm_info()'
        ;;
esac
}


__epm_info_convert_to_pkgnames()
{
    local f owner
    pkg_files=
    pkg_names=
    for f in $1 ; do
        if is_package_file "$f" ; then
            [ -n "$pkg_files" ] && pkg_files="$pkg_files $f" || pkg_files="$f"
        elif [ -e "$f" ] ; then
            owner="$(__do_query_real_file "$f")"
            if [ -n "$owner" ] ; then
                info 'File $f belongs to package $owner'
                [ -n "$pkg_names" ] && pkg_names="$pkg_names $owner" || pkg_names="$owner"
            else
                warning 'Cannot find package owning $f'
                return 1
            fi
        else
            [ -n "$pkg_names" ] && pkg_names="$pkg_names $f" || pkg_names="$f"
        fi
    done
    pkg_filenames=$(strip_spaces "$pkg_files $pkg_names")
}

epm_info()
{
    case "$pkg_options" in
        -h|--help)            # HELPOPT: show this help
            epm_info_help
            return
            ;;
        --requires)           # HELPOPT: print package requires (dependencies)
            epm_requires
            return
            ;;
        --provides)           # HELPOPT: print package provides
            epm_provides
            return
            ;;
        --conflicts)          # HELPOPT: print package conflicts
            epm_conflicts
            return
            ;;
        --obsoletes)          # HELPOPT: print packages obsoleted by this package
            epm_info_obsoletes
            return
            ;;
        --recommends)         # HELPOPT: print recommended packages
            epm_info_recommends
            return
            ;;
        --suggests)           # HELPOPT: print suggested packages
            epm_info_suggests
            return
            ;;
        --changelog)          # HELPOPT: print package changelog
            epm_changelog
            return
            ;;
        --whatdepends)        # HELPOPT: print packages that depend on this
            epm_whatdepends
            return
            ;;
        --whatprovides)       # HELPOPT: print packages that provide the target
            epm_whatprovides
            return
            ;;
    esac

    # if possible, it will put pkg_urls into pkg_files or pkg_names
    if [ -n "$pkg_urls" ] ; then
        __handle_pkg_urls_to_checking
    fi

    # convert files/directories to package names
    __epm_info_convert_to_pkgnames "$pkg_filenames" || exit

    if [ -z "$pkg_filenames" ] ; then
        epm_info_help >&2
        exit 1
    fi

    __epm_info_by_pkgtype || __epm_info_by_pmtype

    return $?
}

# File bin/epm-info_obsoletes:


epm_info_obsoletes_files()
{
    [ -n "$pkg_files" ] || return

    local pkg
    for pkg in $pkg_files ; do
        case $(get_package_type $pkg) in
            rpm)
                docmd rpm -q --obsoletes -p $pkg
                ;;
            deb)
                a='' docmd dpkg -I $pkg | grep "^ *Replaces:" | sed "s|^ *Replaces:||g"
                ;;
            *)
                warning "Obsoletes: unsupported package type for $pkg"
                ;;
        esac
    done
}

epm_info_obsoletes_names()
{
    [ -n "$pkg_names" ] || return

    case $PMTYPE in
        apt-rpm)
            if is_installed $pkg_names ; then
                docmd rpm -q --obsoletes $pkg_names
            else
                EXTRA_SHOWDOCMD=' | grep "Obsoletes:"'
                set_aptcache
                docmd $APTCACHE show $pkg_names | grep "^Obsoletes:" | sed "s|^Obsoletes:||g"
            fi
            ;;
        apt-dpkg|aptitude-dpkg)
            if is_installed $pkg_names ; then
                showcmd dpkg -s $pkg_names
                a='' dpkg -s $pkg_names | grep "^Replaces:" | sed "s|^Replaces:||g"
            else
                EXTRA_SHOWDOCMD=' | grep "Replaces:"'
                set_aptcache
                docmd $APTCACHE show $pkg_names | grep "^Replaces:" | sed "s|^Replaces:||g"
            fi
            ;;
        dnf-rpm|dnf5-rpm)
            if is_installed $pkg_names ; then
                docmd rpm -q --obsoletes $pkg_names
            else
                docmd $DNFCMD repoquery --obsoletes $pkg_names
            fi
            ;;
        yum-rpm)
            docmd rpm -q --obsoletes $pkg_names
            ;;
        urpm-rpm|zypper-rpm)
            docmd rpm -q --obsoletes $pkg_names
            ;;
        pacman)
            if is_installed $pkg_names ; then
                docmd pacman -Qi $pkg_names | grep "^Replaces"
            else
                docmd pacman -Si $pkg_names | grep "^Replaces"
            fi
            ;;
        *)
            fatal 'Have no suitable command for $PMTYPE in epm_info_obsoletes()'
            ;;
    esac
}

epm_info_obsoletes()
{
    [ -n "$pkg_filenames" ] || fatal "Obsoletes: package name is missed"

    epm_info_obsoletes_files
    epm_info_obsoletes_names
}

# File bin/epm-info_recommends:


epm_info_recommends_files()
{
    [ -n "$pkg_files" ] || return

    local pkg
    for pkg in $pkg_files ; do
        case $(get_package_type $pkg) in
            rpm)
                docmd rpm -q --recommends -p $pkg
                ;;
            deb)
                a='' docmd dpkg -I $pkg | grep "^ *Recommends:" | sed "s|^ *Recommends:||g"
                ;;
            *)
                warning "Recommends: unsupported package type for $pkg"
                ;;
        esac
    done
}

epm_info_recommends_names()
{
    [ -n "$pkg_names" ] || return

    case $PMTYPE in
        apt-rpm)
            if is_installed $pkg_names ; then
                docmd rpm -q --recommends $pkg_names
            else
                EXTRA_SHOWDOCMD=' | grep "Recommends:"'
                set_aptcache
                docmd $APTCACHE show $pkg_names | grep "^Recommends:" | sed "s|^Recommends:||g"
            fi
            ;;
        apt-dpkg|aptitude-dpkg)
            if is_installed $pkg_names ; then
                showcmd dpkg -s $pkg_names
                a='' dpkg -s $pkg_names | grep "^Recommends:" | sed "s|^Recommends:||g"
            else
                EXTRA_SHOWDOCMD=' | grep "Recommends:"'
                set_aptcache
                docmd $APTCACHE show $pkg_names | grep "^Recommends:" | sed "s|^Recommends:||g"
            fi
            ;;
        dnf-rpm|dnf5-rpm)
            if is_installed $pkg_names ; then
                docmd rpm -q --recommends $pkg_names
            else
                docmd $DNFCMD repoquery --recommends $pkg_names
            fi
            ;;
        yum-rpm)
            docmd rpm -q --recommends $pkg_names
            ;;
        urpm-rpm|zypper-rpm)
            docmd rpm -q --recommends $pkg_names
            ;;
        pacman)
            if is_installed $pkg_names ; then
                docmd pacman -Qi $pkg_names | grep "^Optional Deps"
            else
                docmd pacman -Si $pkg_names | grep "^Optional Deps"
            fi
            ;;
        *)
            fatal 'Have no suitable command for $PMTYPE in epm_info_recommends()'
            ;;
    esac
}

epm_info_recommends()
{
    [ -n "$pkg_filenames" ] || fatal "Recommends: package name is missed"

    epm_info_recommends_files
    epm_info_recommends_names
}

# File bin/epm-info_suggests:


epm_info_suggests_files()
{
    [ -n "$pkg_files" ] || return

    local pkg
    for pkg in $pkg_files ; do
        case $(get_package_type $pkg) in
            rpm)
                docmd rpm -q --suggests -p $pkg
                ;;
            deb)
                a='' docmd dpkg -I $pkg | grep "^ *Suggests:" | sed "s|^ *Suggests:||g"
                ;;
            *)
                warning "Suggests: unsupported package type for $pkg"
                ;;
        esac
    done
}

epm_info_suggests_names()
{
    [ -n "$pkg_names" ] || return

    case $PMTYPE in
        apt-rpm)
            if is_installed $pkg_names ; then
                docmd rpm -q --suggests $pkg_names
            else
                EXTRA_SHOWDOCMD=' | grep "Suggests:"'
                set_aptcache
                docmd $APTCACHE show $pkg_names | grep "^Suggests:" | sed "s|^Suggests:||g"
            fi
            ;;
        apt-dpkg|aptitude-dpkg)
            if is_installed $pkg_names ; then
                showcmd dpkg -s $pkg_names
                a='' dpkg -s $pkg_names | grep "^Suggests:" | sed "s|^Suggests:||g"
            else
                EXTRA_SHOWDOCMD=' | grep "Suggests:"'
                set_aptcache
                docmd $APTCACHE show $pkg_names | grep "^Suggests:" | sed "s|^Suggests:||g"
            fi
            ;;
        dnf-rpm|dnf5-rpm)
            if is_installed $pkg_names ; then
                docmd rpm -q --suggests $pkg_names
            else
                docmd $DNFCMD repoquery --suggests $pkg_names
            fi
            ;;
        yum-rpm)
            docmd rpm -q --suggests $pkg_names
            ;;
        urpm-rpm|zypper-rpm)
            docmd rpm -q --suggests $pkg_names
            ;;
        *)
            fatal 'Have no suitable command for $PMTYPE in epm_info_suggests()'
            ;;
    esac
}

epm_info_suggests()
{
    [ -n "$pkg_filenames" ] || fatal "Suggests: package name is missed"

    epm_info_suggests_files
    epm_info_suggests_names
}

# File bin/epm-install:


__epm_check_packages_not_found()
{
    local pkg
    for pkg in "$@" ; do
        epm status --valid "$pkg" </dev/null >/dev/null 2>&1 || return 0
    done
    return 1
}

__use_zypper_no_gpg_checks()
{
    a='' zypper install --help 2>&1 | grep -q -- "--no-gpg-checks" && echo "--no-gpg-checks"
}

__separate_sudocmd_foreach()
{
    local cmd_re=$1
    local cmd_in=$2
    shift 2
    separate_installed $@
    if [ -n "$pkg_noninstalled" ] ; then
        sudocmd_foreach "$cmd_re" $pkg_noninstalled || return
    fi
    if [ -n "$pkg_installed" ] ; then
        sudocmd_foreach "$cmd_in" $pkg_installed || return
    fi
    return 0
}

__separate_sudocmd()
{
    local cmd_re=$1
    local cmd_in=$2
    shift 2
    separate_installed $@
    if [ -n "$pkg_noninstalled" ] ; then
        sudocmd $cmd_re $pkg_noninstalled || return
    fi
    if [ -n "$pkg_installed" ] ; then
        sudocmd $cmd_in $pkg_installed || return
    fi
    return 0
}

__epm_apt_install()
{
    local APTOPTIONS="$APTOPTIONS"
    local noremove="$noremove"
    local VIRTAPTOPTIONS=''
    local simulate=''

    [ -n "$dryrun" ] && simulate="--simulate"
    [ -n "$norecommends" ] && APTOPTIONS="$APTOPTIONS -o APT::Install-Recommends=false"
    if [ "$PMTYPE" = "apt-dpkg" ] && [ -n "$force_overwrite" ] ; then
        APTOPTIONS="$APTOPTIONS -o Dpkg::Options::=--force-overwrite"
    fi

    if [ "$PMTYPE" = "apt-rpm" ] ; then
        # https://bugzilla.altlinux.org/44670
        VIRTAPTOPTIONS="-o APT::Install::VirtualVersion=true -o APT::Install::Virtual=true"
        # not for kernel packages
        echo "$*" | grep -q "^kernel-" && VIRTAPTOPTIONS=''
    fi

    if [ -n "$non_interactive" ] ; then
        [ -z "$noremove" ] && [ -z "$force" ] && [ -z "$allow_remove" ] && noremove="--no-remove"
        case $PMTYPE in
            apt-rpm)
                sudocmd apt-get $__EPM_APT_REPO_OPTIONS $simulate -y $noremove --force-yes $VIRTAPTOPTIONS $APTOPTIONS install "$@"
                ;;
            apt-dpkg)
                sudocmd env ACCEPT_EULA=y DEBIAN_FRONTEND=noninteractive apt-get $__EPM_APT_REPO_OPTIONS $simulate -y $noremove --allow-unauthenticated --allow-downgrades --allow-change-held-packages -o Dpkg::Options::="--force-confdef" -o Dpkg::Options::="--force-confold" $APTOPTIONS install "$@"
                ;;
        esac
        return $?
    fi

    APTOPTIONS="$APTOPTIONS -o APT::Sandbox::User=root $(subst_option debug "-o Debug::pkgMarkInstall=1 -o Debug::pkgProblemResolver=1")"
    if [ -n "$parallel" ] && [ -z "$simulate" ] ; then
        info "Downloading packages to the cache... "
        __epm_alt_download_to_cache $VIRTAPTOPTIONS $APTOPTIONS $noremove install "$@"
    fi

    sudocmd apt-get $__EPM_APT_REPO_OPTIONS $simulate $VIRTAPTOPTIONS $APTOPTIONS $noremove install "$@"
}

epm_install_names()
{
    [ -z "$1" ] && return

    # check backend:package syntax (snap:pkg, nix:pkg)
    if __has_backend_syntax "$@" ; then
        __process_backend_arguments epm_install_names "$@"
        return
    fi

    # check repo/package syntax (p10/pkg, sisyphus/pkg)
    if __has_repo_syntax "$@" ; then
        __process_repo_arguments epm_install_names "$@"
        return
    fi

    if [ -n "$download_only" ] ; then
        epm download "$@"
        return
    fi

    warmup_hibase

    if [ -n "$dryrun" ] ; then
        pkg_filenames="$*" epm_simulate
        return
    fi

    if [ -n "$non_interactive" ] ; then
        epm_ni_install_names "$@"
        return
    fi

    if [ -n "$norecommends" ] ; then
        YUMOPTIONS="$YUMOPTIONS --setopt=install_weak_deps=0"
        URPMOPTIONS="$URPMOPTIONS --no-suggests"
        ZYPPEROPTIONS="$ZYPPEROPTIONS --no-recommends"
    fi

    case $PMTYPE in
        apt-rpm|apt-dpkg)
            __epm_apt_install "$@"
            local res=$?
            if [ "$res" = 0 ] ; then
                save_installed_packages $@
            elif [ "$res" = 100 ] ; then
                # only suggest alternatives if packages are not found (not broken deps)
                if __epm_check_packages_not_found $@ ; then
                    local selected
                    selected="$(__epm_suggest_similar_packages_by_list $@)"
                    if [ -n "$selected" ] ; then
                        info "Installing selected: $selected"
                        epm_install_names $selected
                        return $?
                    fi
                fi
            fi
            return $res ;;
        apm-rpm)
            sudocmd apm system install $@
            local res=$?
            [ "$res" = 0 ] && [ "$FULLDISTRNAME" = "ALT Atomic" ] && info "Use 'epm commit' to apply the changes to the system image"
            return $res ;;
        aptitude-dpkg)
            sudocmd aptitude install $@
            return ;;
        deepsolver-rpm)
            sudocmd ds-install $@
            return ;;
        urpm-rpm)
            sudocmd urpmi $URPMOPTIONS $@
            return ;;
        packagekit)
            docmd pkcon install $@
            return ;;
        pkgsrc)
            sudocmd pkg_add -r $@
            return ;;
        pkgng)
            sudocmd pkg install $@
            return ;;
        redox-pkg)
            sudocmd pkg install $@
            return ;;
        emerge)
            sudocmd emerge -uD $@
            return ;;
        pacman)
            sudocmd pacman -S $nodeps $@
            return ;;
        aur-pacman)
            __epm_install_from_aur $@
            return ;;
        yay)
            docmd yay $nodeps $@
            return ;;
        aura)
            sudocmd aura -A $force $nodeps $@
            return ;;
        yum-rpm)
            sudocmd yum $YUMOPTIONS install $(echo "$*" | exp_with_rpm_version | exp_with_arch_suffix)
            return ;;
        dnf-rpm|dnf5-rpm)
            sudocmd $DNFCMD $__EPM_DNF_REPO_OPTIONS install $YUMOPTIONS $(echo "$*" | exp_with_rpm_version | exp_with_arch_suffix)
            return ;;
        snappy)
            sudocmd snappy install $@
            return ;;
        zypper-rpm)
            sudocmd zypper install $ZYPPEROPTIONS $@
            return ;;
        mpkg)
            sudocmd mpkg install $@
            return ;;
        eopkg)
            sudocmd eopkg $(subst_option nodeps --ignore-dependency) install $@
            return ;;
        stplr)
            sudocmd stplr install $@
            return ;;
        pisi)
            sudocmd pisi $(subst_option nodeps --ignore-dependency) install $@
            return ;;
        conary)
            sudocmd conary update $@
            return ;;
        npackd)
            # FIXME: correct arg
            __separate_sudocmd_foreach "npackdcl add --package=" "npackdcl update --package=" $@
            return ;;
        slackpkg)
            __separate_sudocmd_foreach "/usr/sbin/slackpkg install" "/usr/sbin/slackpkg upgrade" $@
            return ;;
        homebrew)
            # FIXME: sudo and quote
            SUDO='' __separate_sudocmd "brew install" "brew upgrade" "$@"
            return ;;
        opkg)
            [ -n "$force" ] && force=-force-depends
            sudocmd opkg $force install $@
            return ;;
        nix)
            __separate_sudocmd "nix-env --install" "nix-env --upgrade" "$@"
            return ;;
        apk)
            sudocmd apk add $@
            return ;;
        tce)
            sudocmd tce-load -wi $@
            return ;;
        guix)
            __separate_sudocmd "guix package -i" "guix package -i" $@
            return ;;
        termux-pkg)
            sudocmd pkg install $@
            return ;;
        android)
            fatal "We still have no idea how to use package repository, ever if it is F-Droid."
            return ;;
        aptcyg)
            sudocmd apt-cyg install $@
            return ;;
        xbps)
            sudocmd xbps-install $@
            return ;;
        nix)
            info "When you ask Nix to install a package, it will first try to get it in pre-compiled form from a binary cache. By default, Nix will use the binary cache https://cache.nixos.org; it contains binaries for most packages in Nixpkgs. Only if no binary is available in the binary cache, Nix will build the package from source."
            sudocmd nix-env -iA $@
            return ;;
        appget|winget)
            sudocmd $PMTYPE install $@
            return ;;
        *)
            fatal 'Have no suitable install command for $PMTYPE'
            ;;
    esac
}

epm_ni_install_names()
{
    [ -z "$1" ] && return

    # forbid package removal by default in non-interactive mode
    [ -z "$noremove" ] && [ -z "$force" ] && [ -z "$allow_remove" ] && noremove="--no-remove"

    if [ -n "$norecommends" ] ; then
        YUMOPTIONS="$YUMOPTIONS --setopt=install_weak_deps=0"
        URPMOPTIONS="$URPMOPTIONS --no-suggests"
        ZYPPEROPTIONS="$ZYPPEROPTIONS --no-recommends"
    fi

    case $PMTYPE in
        apt-rpm|apt-dpkg)
            __epm_apt_install "$@"
            return ;;
        apm-rpm)
            sudocmd apm system install $@
            return ;;
        aptitude-dpkg)
            sudocmd env ACCEPT_EULA=y DEBIAN_FRONTEND=noninteractive aptitude -y install $@
            return ;;
        yum-rpm)
            sudocmd yum -y $YUMOPTIONS install $(echo "$*" | exp_with_rpm_version | exp_with_arch_suffix)
            return ;;
        dnf-rpm|dnf5-rpm)
            sudocmd $DNFCMD $__EPM_DNF_REPO_OPTIONS install -y $(subst_option noremove '' --allowerasing) $YUMOPTIONS $(echo "$*" | exp_with_rpm_version | exp_with_arch_suffix)
            return ;;
        urpm-rpm)
            sudocmd urpmi --auto $URPMOPTIONS $@
            return ;;
        zypper-rpm)
            # FIXME: returns true ever no package found, need check for "no found", "Nothing to do."
            yes | sudocmd zypper --non-interactive $ZYPPEROPTIONS install $(subst_option noremove --no-force-resolution) $@
            return ;;
        packagekit)
            docmd pkcon install --noninteractive $@
            return ;;
        pkgsrc)
            sudocmd pkg_add -r $@
            return ;;
        pkgng)
            sudocmd pkg install -y $@
            return ;;
        emerge)
            sudocmd emerge -uD $@
            return ;;
        pacman)
            sudocmd pacman -S --noconfirm $nodeps $@
            return ;;
        aur-pacman)
            __epm_ni_install_from_aur $@
            return ;;
        yay)
            docmd yay --noconfirm $nodeps $@
            return ;;
        aura)
            sudocmd aura -A $force $nodeps $@
            return ;;
        npackd)
            #  npackdcl update --package=<package> (remove old and install new)
            sudocmd npackdcl add --package="$*"
            return ;;
        choco)
            docmd choco install $@
            return ;;
        opkg)
            sudocmd opkg -force-defaults install $@
            return ;;
        eopkg)
            sudocmd eopkg --yes-all install $@
            return ;;
        pisi)
            sudocmd pisi --yes-all install $@
            return ;;
        stplr)
            sudocmd stplr install -y $@
            return ;;
        nix)
            sudocmd nix-env --install $@
            return ;;
        apk)
            sudocmd apk add $@
            return ;;
        tce)
            sudocmd tce-load -wi $@
            return ;;
        xbps)
            sudocmd xbps-install -y $@
            return ;;
        appget|winget)
            sudocmd $PMTYPE -s install $@
            return ;;
        homebrew)
            # FIXME: sudo and quote
            SUDO='' __separate_sudocmd "brew install" "brew upgrade" $@
            return ;;
        termux-pkg)
            sudocmd pkg install $@
            return ;;
        slackpkg)
            # FIXME: broken status when use batch and default answer
            __separate_sudocmd_foreach "/usr/sbin/slackpkg -batch=on -default_answer=yes install" "/usr/sbin/slackpkg -batch=on -default_answer=yes upgrade" $@
            return ;;
        *)
            fatal 'Have no suitable appropriate install command for $PMTYPE'
            ;;
    esac
}

__epm_check_if_rpm_already_installed()
{
    # Not: we can make optimize if just check version?
    LC_ALL=C sudorun rpm -Uvh --test "$@" 2>&1 | grep -q "is already installed"
}

__handle_direct_install()
{
    case "$BASEDISTRNAME" in
        "alt")
            local pkg url
            for pkg in $pkg_names ; do
                url=$(__epm_get_altpkg_url $pkg)
                [ -n "$url" ] || continue
                # TODO: use estrlist
                pkg_urls="$pkg_urls $url"
            done
            # FIXME: need remove
            pkg_names=""
            ;;
    esac
}

__epm_check_if_src_rpm()
{
    local pkg
    for pkg in $@ ; do
        echo "$pkg" | grep -q "\.src\.rpm" && fatal "Installation of a source packages (like '$pkg') is not supported."
    done
}

__epm_if_command_path()
{
    is_dirpath "$1" && rhas "$1" "bin/" && ! rhas "$1" "/home"
}

__epm_get_replacepkgs()
{
    [ -n "$2" ] && echo '--replacepkgs' && return
    # always use --replacepkgs with --force to avoid duplicates (rpm bug with same NEVR)
    [ -n "$force" ] && echo '--replacepkgs' && return
}

epm_install_files()
{
    local files="$*"
    [ -z "$files" ] && return

    # TODO: enable support only for systems with support for it
    # on some systems install target can be a real path
    # use hi-level for install by command path (f.i. epm install /usr/bin/git)
    if __epm_if_command_path $files ; then
        epm_install_names $files
        return
    elif is_dirpath "$1" && [ ! -f "$1" ] ; then
        file="$1"
        fatal 'Can not install non-existent file $file'
    fi

    # repack and install if there are packages not in native format
    __epm_repack_if_needed $files && return

    case "$BASEDISTRNAME" in
        "alt")
            epm_install_files_alt $files
            return
            ;;
    esac

    case $PMTYPE in
        apt-dpkg|aptitude-dpkg)
            epm_install_files_apt_dpkg $files
            return
            ;;

       *-rpm)
            epm_install_files_rpm $files
            return
            ;;
    esac


    # check save_only before commands without repack supporting
    if [ -n "$save_only" ] ; then
        echo
        cp -v $files "$EPMCURDIR"
        return
    fi

    if [ -n "$put_to_repo" ] ; then
        epm_put_to_repo $files
        return
    fi


    case $PMTYPE in
        packagekit)
            docmd pkcon install-local $files
            return ;;
        pkgsrc)
            sudocmd pkg_add $files
            return ;;
        pkgng)
            local PKGTYPE="$(get_package_type $files)"
            case "$PKGTYPE" in
                tbz)
                    sudocmd pkg_add $files
                    ;;
                *)
                    sudocmd pkg add $files
                    ;;
            esac
            return ;;
        android)
            sudocmd pm install $files
            return ;;
        eopkg)
            sudocmd eopkg install $files
            return ;;
        pisi)
            sudocmd pisi install $files
            return ;;
        emerge)
            sudocmd epm_install_emerge $files
            return ;;
        pacman)
            sudocmd pacman -U --noconfirm $nodeps $files && return
            local RES=$?

            [ -n "$nodeps" ] && return $RES
            sudocmd pacman -U $files
            return ;;
        slackpkg)
            # FIXME: check for full package name
            # FIXME: broken status when use batch and default answer
            __separate_sudocmd_foreach "/sbin/installpkg" "/sbin/upgradepkg" $files
            return ;;
    esac

    # other systems can install file package via ordinary command
    epm_install_names $files
}


epm_install()
{
    if [ "$BASEDISTRNAME" = "alt" ] ; then
        if is_taskarg $pkg_names; then
            if [ -n "$interactive" ] ; then
                confirm_info 'You are about to install $pkg_names task(s) from https://git.altlinux.org.'
            fi
            epm_install_alt_tasks $pkg_names
            return
        fi
        # only one url really
        if is_taskurl "$pkg_urls" ; then
            local task="$(basename "$pkg_urls")"
            local taskurl="$(dirname "$pkg_urls")"
            pkg_urls=""
            if [ -n "$interactive" ] ; then
                confirm_info 'You are about to install task $task from $taskurl.'
            fi
            epm_install_alt_tasks "$task"
            return
        fi
    fi

    if [ -n "$update_repo" ] ; then
        epm_update || { [ -n "$force" ] || return ; }
    fi

    if [ -n "$manual_requires" ] ; then
        local pkg_names="$pkg_names $(docmd epm requires --short $pkg_names)"
    fi

    if [ -n "$show_command_only" ] ; then
        # TODO: handle pkg_urls too
        epm_print_install_files_command $pkg_files
        epm_print_install_names_command $pkg_names
        return
    fi

    if [ -n "$interactive" ] && [ -n "$pkg_names$pkg_files$pkg_urls" ] ; then
        local pkgs="$pkg_names $pkg_files $pkg_urls"
        confirm_info 'You are about to install $pkgs package(s).'
        # TODO: for some packages with dependencies apt will ask later again
    fi

    if [ -n "$direct" ] && [ -z "$repack" ] ; then
        # it will put pkg_urls into pkg_files and reconstruct pkg_filenames
        __handle_direct_install
    fi

    if [ -n "$pkg_urls" ] ; then
        if [ -n "$repack" ] ; then
            # pass URLs directly to repack (it will download and keep pkg_urls_downloaded)
            epm repack --install $pkg_urls $pkg_files
            return
        fi
        # it will put downloaded by pkg_urls packages to pkg_files and reconstruct pkg_filenames
        __handle_pkg_urls_to_install
    fi

    [ -z "$pkg_files$pkg_names" ] && info "Empty install list was skipped" && return 22

    # to be filter happy
    warmup_lowbase

    # Note: filter_out_installed_packages depends on skip_installed flag
    local names="$(echo $pkg_names | filter_out_installed_packages)"
    #local names="$(echo $pkg_names | exp_with_arch_suffix | filter_out_installed_packages)"
    local files="$(echo $pkg_files | filter_out_installed_packages)"

    # can be empty only after all installed packages were skipped
    if [ -z "$files$names" ] ; then
        # TODO: assert $skip_installed
        [ -n "$verbose" ] && info "Empty install list was skipped (filtered out, all requested packages is already installed)"
        # FIXME: see to_remove below
        return 0
    fi

    if [ -n "$names" ] && [ -z "$direct" ] ; then
        # it is useful for first time running
        update_repo_if_needed
    fi

    case "$BASEDISTRNAME" in
        "alt")
            epm_install_alt_names $names || return
            ;;
        *)
            # FIXME: see to_remove below
            epm_install_names $names || return
            ;;
    esac

    [ -z "$files" ] && debug "Empty install files list was skipped" && return 0

    if [ -n "$download_only" ] ; then
        # save files to the current dir before install and repack
        echo
        cp -v $files "$EPMCURDIR"
        return
    fi

    if [ -n "$repack" ] ; then
        # repack binary files if asked
        epm repack --install $files
        return
    fi

    epm_install_files $files
}

# File bin/epm-install-alt:

[ -n "$EPM_USE_LOCAL_REPO" ] && use_local_repo="$EPM_USE_LOCAL_REPO"

[ "$FULLDISTRNAME" = "ALT Atomic" ] && use_local_repo=1

epm_install_files_alt_via_repo()
{
    local files="$*"
    [ -n "$files" ] || return

    local repodir="$epm_vardir/local-repo"

    # create repo and put packages to it
    [ -d "$repodir" ] || sudocmd epm repo create $repodir
    sudocmd epm repo pkgadd $repodir $files
    sudocmd epm repo index $repodir

    #docmd epm repo save

    docmd epm repo add --name "local-repo" $repodir
    docmd epm update

    # install with name=version
    # TODO: improve
    st=''
    for i in $files ; do
        st="$st $(epm print name for package $i)=$(epm print version for package $i)"
    done
    docmd epm install $st

    # the repo will used in epm image s supply
    #docmd epm repo restore
}

epm_install_files_alt()
{
    local files="$*"
    [ -z "$files" ] && return

    # TODO: check read permissions
    # sudo test -r FILE
    # do not fallback to install_names if we have no permissions

    __epm_print_warning_for_nonalt_packages $files

    if [ -n "$save_only" ] ; then
        echo
        cp -v $files "$EPMCURDIR"
        return
    fi

    # install packages via local repo if enabled (apt only: it uses name=version install)
    if [ -n "$use_local_repo" ] && [ "$PMTYPE" = "apt-rpm" ] ; then
        [ -n "$nodeps" ] && warning "Option --nodeps is not supported with local repo, ignored"
        epm_install_files_alt_via_repo $files
        return
    fi

    if [ -n "$put_to_repo" ] ; then
        epm_put_to_repo $files
        return
    fi

    __epm_check_if_src_rpm $files

    __epm_check_vendor $files
    epm repack --check-repack-rule $files

    # --replacepkgs: Install the Package Even If Already Installed
    local replacepkgs="$(__epm_get_replacepkgs $files)"
    sudocmd rpm -Uvh $replacepkgs $(subst_option dryrun --test) $force $noscripts $nodeps $files && save_installed_packages $files && return
    local RES=$?
    # TODO: check rpm result code and convert it to compatible format if possible
    __epm_check_if_rpm_already_installed $force $replacepkgs $noscripts $nodeps $files && return

    # if run with --nodeps, do not fallback on hi level
    [ -n "$nodeps" ] && return $RES

    # separate second output
    info

    # Workround for https://bugzilla.altlinux.org/56327
    # TODO: check apt version
    if is_file_greater_2gb $files ; then
        direct="--direct"
    fi

    # TODO: check rpm version
    if is_file_greater_4gb $files ; then
        fatal "Only RPM 6 can install packages larger than 4 GB"
    fi

    # try install via apt/dnf if we could't install package file via rpm (we guess we need install requirements firsly)
    if [ -z "$direct" ] && [ -z "$noscripts" ] ; then
        case "$PMTYPE" in
            apt-rpm|dnf-rpm|dnf5-rpm)
                epm_install_names $files
                return
                ;;
        esac
    fi

    # TODO: use it always (apt can install version from repo instead of a file package)
    [ "$PMTYPE" = "apt-rpm" ] && info "Workaround for install packages via apt with --noscripts (see https://bugzilla.altlinux.org/44670)"
    info "Firstly install package requrements …"
    # names of packages to be installed
    local fl="$(epm print name for package $files)"
    local req="$(docmd epm req --short $files)" || return
    # exclude package names from requires (req - fl)
    req="$(estrlist exclude "$fl" "$req")"
    # TODO: can we install only requires via apt?
    docmd epm install --skip-installed $req || return

    # retry with rpm
    # --replacepkgs: Install the Package Even If Already Installed
    local replacepkgs="$(__epm_get_replacepkgs $files)"
    sudocmd rpm -Uvh $replacepkgs $(subst_option dryrun --test) $force $noscripts $nodeps $files && save_installed_packages $files
}

__epm_alt_kernel_module_flavour()
{
    local n="${1#kernel-modules-}" f
    for f in "$(echo "$n" | sed -n 's|.*-\([0-9]\+\.[0-9]\+\)$|\1|p')" "$(echo "$n" | sed -n 's|.*-\([a-z]\+-def\)$|\1|p')" "${n##*-}" ; do
        [ -n "$f" ] && [ "$f" != "$n" ] || continue
        if echo "$f" | grep -q -E '^([0-9]+\.[0-9]+|[a-z]+-def)$' || a='' rpm -q "kernel-image-$f" >/dev/null 2>&1 ; then
            echo "${n%-"$f"} $f"
            return
        fi
    done
    echo "$n $(__ak_flavour_from_release "$(__ak_uname_r)")"
}

epm_install_alt_kernel_module()
{
    [ -n "$1" ] || return 0

    local list='' kmf flavour module
    for kmf in "$@" ; do
        list="$list
$(__epm_alt_kernel_module_flavour "$kmf")"
    done

    for flavour in $(echo "$list" | cut -d' ' -f2 | grep . | sort -u) ; do
        local addopts=''
        for module in $(echo "$list" | grep " $flavour\$" | cut -d' ' -f1) ; do
            addopts="$addopts -A $module"
        done
        epm_kernel_update -t "$flavour" $addopts || return
    done
}


epm_install_alt_names()
{
    [ -z "$1" ] && return

    # check repo/package syntax (p10/pkg, sisyphus/pkg)
    if __has_repo_syntax "$@" ; then
        __process_repo_arguments epm_install_alt_names "$@"
        return
    fi

    local kmlist=''
    local kilist=''
    local installnames=''

    while [ -n "$1" ] ; do
        local pkgname
        pkgname="$1"
        if echo "$pkgname" | grep -q "^kernel-image-" && ! echo "$pkgname" | grep -q -- "-debuginfo" ; then
            # kernel-image-6.12, kernel-image-std-def or kernel-image-6.12-6.12.10-alt1
            kilist="$kilist $pkgname"
        elif echo "$pkgname" | grep -q -E -- '[#=]|-[0-9][^-]*-alt[^-]*$' ; then
            # pass install with full pkgnames (with version)
            installnames="$installnames $pkgname"
        elif echo "$pkgname" | grep -q "^kernel-modules-" ; then
            # virtualbox[-6.12]
            kmlist="$kmlist $pkgname"
        else
            installnames="$installnames $pkgname"
        fi
        shift
    done

    epm_install_names $installnames || return
    epm_install_alt_kernel_module $kmlist || return

    # install kernel images via update-kernel logic (handles modules automatically)
    if [ -n "$kilist" ] ; then
        local kpkg
        for kpkg in $kilist ; do
            if echo "$kpkg" | grep -q -E -- '[#=]|-[0-9][^-]*-alt[^-]*$' ; then
                epm_kernel_update -r "$kpkg" || return
            else
                epm_kernel_update -t "${kpkg#kernel-image-}" || return
            fi
        done
    fi
}

apt_repo_prepare()
{
    assure_exists apt-repo
    [ -n "$non_interactive" ] || return

    set_sudo
    trap "$SUDO rm /etc/apt/apt.conf.d/eepm-apt-noninteractive.conf 2>/dev/null" EXIT
    echo 'APT::Get::Assume-Yes "true";' | $SUDO tee /etc/apt/apt.conf.d/eepm-apt-noninteractive.conf >/dev/null
}

apt_repo_after()
{
    [ -n "$non_interactive" ] || return

    $SUDO rm /etc/apt/apt.conf.d/eepm-apt-noninteractive.conf 2>/dev/null
}

prepare_task_packages()
{
    # Sets global vars:
    #   installlist             — final list of packages to install
    #   requested_task_packages — packages explicitly requested from a task
    #   unique_tasks            — unique task names from args
    #   plain_packages          — package names given without a task (from the repos)

    installlist=""
    requested_task_packages=""
    unique_tasks=""
    plain_packages=""
    local seen_tasks=""
    local task_packages=""

    for arg in "$@"; do
        # Parse argument: 123456, 123456/pkg, task/123456, task/123456/pkg
        local task="$(get_tasknumber_from_arg "$arg")"
        local pkg="$(get_pkgname_from_taskarg "$arg")"

        if [ -z "$task" ] ; then
            plain_packages="$plain_packages $arg"
            continue
        fi

        # Fetch task packages once per unique task
        if ! echo " $seen_tasks " | grep -q " $task "; then
            unique_tasks="$unique_tasks $task"
            task_packages=$(get_task_packages "$task")
            seen_tasks="$seen_tasks $task"
        fi

        # Add specific package or all task packages to install list
        if [ -n "$pkg" ]; then
            installlist="$installlist $pkg"
            requested_task_packages="$requested_task_packages $pkg"
        else
            installlist="$installlist $task_packages"
        fi
    done
}

__epm_download_alt_task_files()
{
    local names="$1"
    shift
    local tmpdir
    tmpdir="$(mktemp -d)" || fatal
    remove_on_exit "$tmpdir"
    __download_task_rpms "$tmpdir" "$@"
    local f
    task_files=''
    for f in "$tmpdir"/*.rpm ; do
        [ -e "$f" ] || continue
        estrlist contains "$(epm print name for package "$f")" "$names" || continue
        task_files="$task_files $f"
    done
    [ -n "$task_files" ] || fatal "No packages downloaded from task(s)"
}

__epm_install_alt_task_files()
{
    local names="$1" f task_names=''
    __epm_download_alt_task_files "$@"
    epm_install_files $task_files || return
    # install packages missed in the task(s) (f.i., plain names from the repos) by names
    for f in $task_files ; do
        task_names="$task_names $(epm print name for package "$f")"
    done
    names="$(estrlist exclude "$task_names" "$names")"
    [ -z "$names" ] || epm_install_names $names
}

__epm_alt_task_drop_devel()
{
    estrlist reg_exclude ".*-devel .*-devel-static .*-checkinstall .*-debuginfo" "$1"
}

__epm_alt_task_drop_i586_dups()
{
    local i res=''
    for i in $1 ; do
        case "$i" in
            i586-*)
                estrlist contains "${i#i586-}" "$1" && continue
                ;;
        esac
        res="$res $i"
    done
    echo $res
}

__epm_install_alt_task_list()
{
    local installlist="$1" res
    shift

    # print commands only: don't update indexes or download/install packages
    if [ -n "$show_command_only" ] ; then
        local task
        for task in "$@" ; do
            echo "epm repo add $task"
        done
        echo "epm update"
        epm_print_install_names_command $installlist
        return
    fi

    if [ "$PMTYPE" != "apt-rpm" ] ; then
        # dnf without APT-RPM repos support: install task packages as files
        if ! __alt_dnf_supports_aptrpm ; then
            __epm_install_alt_task_files "$installlist" "$@"
            return
        fi
        __use_tmp_dnf_for_tasks "$@" || return 1
        (pkg_names="$installlist" epm_install)
        res=$?
        __EPM_DNF_REPO_OPTIONS=''
        return $res
    fi

    __use_tmp_apt_for_tasks "$@" || return 1
    (pkg_names="$installlist" epm_install)
}

epm_install_alt_tasks()
{

    prepare_task_packages "$@"

    [ -n "$verbose" ] && info "Packages from task(s): $installlist"

    # skip i586- packages duplicating 64 bit ones on install
    installlist="$(__epm_alt_task_drop_i586_dups "$installlist")"

    if [ -n "$full" ] ; then
        installlist="$(estrlist reg_exclude ".*-checkinstall .*-debuginfo" "$installlist")"
    else
        installlist="$(__epm_alt_task_drop_devel "$installlist")"
    fi
    # Keep packages explicitly requested as task/PACKAGE.  In particular,
    # a task may be used to install a -devel or i586- subpackage.
    installlist="$(estrlist union "$installlist $requested_task_packages")"

    # plain package names (without a task) are installed from the repos as is
    installlist="$(estrlist union "$installlist $plain_packages")"

    [ -n "$verbose" ] && info "Packages to install: $installlist"

    if [ -z "$installlist" ] ; then
        warning 'No packages available for install from task(s)' "$*"
        return 22
    fi

    __epm_install_alt_task_list "$installlist" $unique_tasks
}

# File bin/epm-install-apt-dpkg:

epm_install_files_apt_dpkg()
{
    local files="$*"
    [ -z "$files" ] && return

    # the new version of the conf. file is installed with a .dpkg-dist suffix
    if [ -n "$non_interactive" ] ; then
        DPKGOPTIONS="--force-confdef --force-confold"
    fi

    if [ -n "$save_only" ] ; then
        echo
        cp -v $files "$EPMCURDIR"
        return
    fi

    if [ -n "$put_to_repo" ] ; then
        epm_put_to_repo $files
        return
    fi

    [ -n "$noscripts" ] && warning 'Option --noscripts is not supported for deb packages (dpkg has no such option), package scripts will be run.'

    # TODO: if dpkg can't install due missed deps, trying with apt (as for now, --refuse-depends, --refuse-breaks don't help me)

    if [ -n "$force_overwrite" ] ; then
        DPKGOPTIONS="$DPKGOPTIONS --force-overwrite"
    fi

    if [ -n "$nodeps" ] || [ -n "$force_overwrite" ] ; then
        sudocmd dpkg $DPKGOPTIONS -i $files
        return
    fi

    # for too old apt-get
    # TODO: check apt-get version?
    apt_can_install_files='1'
    if [ "$DISTRNAME" = "Ubuntu" ] ; then
        [ "$DISTRVERSION" = "14.04" ] && apt_can_install_files=''
        [ "$DISTRVERSION" = "12.04" ] && apt_can_install_files=''
    fi

    if [ -n "$apt_can_install_files" ] ; then
        # TODO: don't resolve fuzzy dependencies ()
        # are there apt that don't support dpkg files to install?
        epm_install_names $(make_filepath $files)
        return
    fi

    # old way:

    sudocmd dpkg $DPKGOPTIONS -i $files
    local RES=$?

    # return OK if all is OK
    [ "$RES" = "0" ] && return $RES

    # TODO: workaround with epm-check needed only for very old apt

    # run apt -f install if there are were some errors during install
    epm_check

    # repeat install for get correct status
    sudocmd dpkg $DPKGOPTIONS -i $files
}

# File bin/epm-install-arch:

__epm_install_from_aur()
{
    # Try AUR helpers in order of popularity
    if is_command yay ; then
        docmd yay -S "$@"
        return
    fi

    if is_command paru ; then
        docmd paru -S "$@"
        return
    fi

    if is_command pikaur ; then
        docmd pikaur -S "$@"
        return
    fi

    if is_command trizen ; then
        docmd trizen -S "$@"
        return
    fi

    # Fallback to manual makepkg
    info "No AUR helper found (yay, paru, pikaur, trizen), using makepkg..."
    __epm_install_from_aur_makepkg "$@"
}

__epm_ni_install_from_aur()
{
    # Try AUR helpers in order of popularity
    if is_command yay ; then
        docmd yay --noconfirm -S "$@"
        return
    fi

    if is_command paru ; then
        docmd paru --noconfirm -S "$@"
        return
    fi

    if is_command pikaur ; then
        docmd pikaur --noconfirm -S "$@"
        return
    fi

    if is_command trizen ; then
        docmd trizen --noconfirm -S "$@"
        return
    fi

    # Fallback to manual makepkg
    info "No AUR helper found (yay, paru, pikaur, trizen), using makepkg..."
    __epm_install_from_aur_makepkg "$@"
}

__epm_install_from_aur_makepkg()
{
    local pkg

    assure_exists git
    assure_exists makepkg base-devel

    for pkg in "$@" ; do
        local tmpdir
        tmpdir="$(mktemp -d)" || fatal "Could not create temporary directory"

        # Clone the AUR package
        info "Cloning $pkg from AUR..."
        if docmd git clone "https://aur.archlinux.org/$pkg.git" "$tmpdir/$pkg" ; then
            # Build package
            if ( cd "$tmpdir/$pkg" && docmd makepkg -s --noconfirm ) ; then
                # Install built package
                docmd epm install "$tmpdir/$pkg"/*.pkg.tar.*
            else
                warning "Failed to build $pkg from AUR"
            fi
        else
            warning "Failed to clone $pkg from AUR"
        fi

        rm -rf "$tmpdir"
    done
}

# File bin/epm-installed:



separate_installed()
{
    pkg_installed=
    pkg_noninstalled=
    for i in "$@" ; do
        is_installed $i && pkg_installed="$pkg_installed $i" || pkg_noninstalled="$pkg_noninstalled $i"
    done
}

epm_installed_help()
{
    message 'epm installed - check presence of package(s)
Usage: epm installed [options] <package>
'
    get_help HELPOPT $SHAREDIR/epm-installed
}

epm_installed()
{
    case "$pkg_options" in
        -h|--help)          # HELPOPT: show this help
            epm_installed_help
            return
            ;;
        --virtual)          # HELPOPT: check if virtual package has an installed provider
            is_installed_virtual "$pkg_names"
            return
            ;;
        --real)             # HELPOPT: check if real (non-virtual) package is installed
            is_installed_real "$pkg_names"
            return
            ;;
        --resolve)          # HELPOPT: print installed package names for package names, virtual names or files
            [ -n "$pkg_filenames" ] || fatal "Package name is missed"
            resolve_installed_packages $pkg_filenames
            return
            ;;
    esac
    [ -n "$pkg_names" ] || fatal "is_installed: package name is missed"
    is_installed "$pkg_names"
}

# File bin/epm-install-emerge:



__emerge_install_ebuild()
{
    local EBUILD="$1"
    [ -s "$EBUILD" ] || fatal '.ebuild file $EBUILD is missed'

    # load ebuild and get vars
    . $(pwd)/$EBUILD
    [ -n "$SRC_URI" ] || fatal 'Can'\''t load SRC_URI from $EBUILD'

    # try to detect tarballs
    local TARBALLS=
    local BASEDIR=$(dirname $EBUILD)
    for i in $SRC_URI ; do
        [ -s "$BASEDIR/$(basename $i)" ] || continue
        TARBALLS="$TARBALLS $BASEDIR/$(basename $i)"
    done

    local PORTAGENAME=epm
    local LP=/usr/local/portage/$PORTAGENAME
    docmd mkdir -p $LP/
    MAKECONF=/etc/portage/make.conf
    [ -r "$MAKECONF" ] || MAKECONF=/etc/make.conf
    if ! grep -v "^#" $MAKECONF | grep -q $LP ; then
        echo "PORTDIR_OVERLAY=\"$LP \${PORTDIR_OVERLAY}\"" >>$MAKECONF
        # Overlay name
        mkdir -p $LP/profiles/
        echo "$PORTAGENAME" > $LP/profiles/repo_name
    fi

    # copy tarballs
    local DDIR=/usr/portage/distfiles
    # FIXME: use independent dir
    [ -d /var/calculate/remote/distfiles ] && DDIR=/var/calculate/remote/distfiles
    docmd cp -f $TARBALLS $DDIR/ || return

    # copy ebuild
    docmd cp -f $EBUILD $LP/ || return
    cd $LP
    docmd ebuild $(basename $EBUILD) digest
    cd -
    # FIXME: more correcty get name
    local PKGNAME=$(echo $EBUILD | sed -e "s|-[0-9].*||g")
    docmd emerge -av $PKGNAME || return
}

__emerge_install_tbz2()
{
    local TGDIR=/usr/portage/packages/app-arch
    mkdir -p $TGDIR
    cp $i $TGDIR || return
    docmd emerge --usepkg $TGDIR/$(basename $i) || return
}

epm_install_emerge()
{
    local EBUILD=
    #local TARBALLS=
    local i

    # search ebuild in the args
    for i in $* ; do
        if echo $i | grep -q ebuild ; then
            __emerge_install_ebuild $i || return
        elif echo $i | grep -q "\.tbz2$" ; then
            __emerge_install_tbz2 $i || return
    #    else
    #        TARBALLS="$TARBALLS $i"
        fi
    done
}

# File bin/epm-install-print-command:


epm_print_install_files_command()
{
    # print out low level command by default (wait --low-level for control it)
    #[ -z "$1" ] && return
    [ -z "$1" ] && [ -n "$pkg_names" ] && return
    case $PMTYPE in
        *-rpm)
            echo "rpm -Uvh --force $nodeps $*"
            ;;
        *-dpkg)
            echo "dpkg -i $*"
            ;;
        pkgsrc)
            echo "pkg_add $*"
            ;;
        pkgng)
            echo "pkg add $*"
            ;;
        emerge)
            # need be placed in /usr/portage/packages/somewhere
            echo "emerge --usepkg $*"
            ;;
        pacman)
            echo "pacman -U --noconfirm $nodeps $*"
            ;;
        slackpkg)
            echo "/sbin/installpkg $*"
            ;;
        npackd)
            echo "npackdcl add --package=$*"
            ;;
        opkg)
            echo "opkg install $*"
            ;;
        eopkg)
            echo "eopkg install $*"
            ;;
        pisi)
            echo "pisi install $*"
            ;;
        android)
            echo "pm install $*"
            ;;
        termux-pkg)
            echo "pkg install $*"
            ;;
        aptcyg)
            echo "apt-cyg install $*"
            ;;
        tce)
            echo "tce-load -wi $*"
            ;;
        xbps)
            echo "xbps-install -y $*"
            ;;
        appget|winget)
            echo "$PMTYPE install -s $*"
            ;;
        homebrew)
            # FIXME: sudo and quote
            echo "brew install $*"
            ;;

        *)
            fatal 'Have no suitable appropriate install command for $PMTYPE'
            ;;
    esac
}

epm_print_install_names_command()
{
    # check for pkg_files to support print out command without pkg names in args
    #[ -z "$1" ] && [ -n "$pkg_files" ] && return
    [ -z "$1" ] && return

    if [ -n "$norecommends" ] ; then
        APTOPTIONS="$APTOPTIONS -o APT::Install-Recommends=false"
        YUMOPTIONS="$YUMOPTIONS --setopt=install_weak_deps=0"
        URPMOPTIONS="$URPMOPTIONS --no-suggests"
        ZYPPEROPTIONS="$ZYPPEROPTIONS --no-recommends"
    fi

    case $PMTYPE in
        apt-rpm)
            echo "apt-get -y --force-yes -o APT::Install::VirtualVersion=true -o APT::Install::Virtual=true $APTOPTIONS install $*"
            return ;;
        apt-dpkg)
            # this command  not for complex use. ACCEPT_EULA=y DEBIAN_FRONTEND=noninteractive
            echo "apt-get -y --allow-unauthenticated --allow-downgrades --allow-change-held-packages $APTOPTIONS install $*"
            return ;;
        apm-rpm)
            echo "apm system install $*"
            return ;;
        aptitude-dpkg)
            echo "aptitude -y install $*"
            return ;;
        yum-rpm)
            echo "yum -y $YUMOPTIONS install $*"
            return ;;
        dnf-rpm|dnf5-rpm)
            echo "$DNFCMD install -y $YUMOPTIONS --allowerasing $*"
            return ;;
        urpm-rpm)
            echo "urpmi --auto $URPMOPTIONS $*"
            return ;;
        zypper-rpm)
            echo "zypper --non-interactive $ZYPPEROPTIONS install $*"
            return ;;
        packagekit)
            echo "pkcon --noninteractive $*"
            return ;;
        pacman)
            echo "pacman -S --noconfirm $*"
            return ;;
        choco)
            echo "choco install $*"
            return ;;
        nix)
            echo "nix-env --install $*"
            return ;;
        eopkg)
            echo "eopkg install $*"
            return ;;
        pisi)
            echo "pisi install $*"
            return ;;
        termux-pkg)
            echo "pkg install $*"
            return ;;
        appget|winget)
            echo "$PMTYPE install $*"
            return ;;
        *)
            fatal 'Have no suitable appropriate install command for $PMTYPE'
            ;;
    esac
}

# File bin/epm-install-rpm:

epm_install_files_rpm()
{
    local files="$*"
    [ -z "$files" ] && return

    if [ -n "$save_only" ] ; then
        echo
        cp -v $files "$EPMCURDIR"
        return
    fi

    if [ -n "$put_to_repo" ] ; then
        epm_put_to_repo $files
        return
    fi

    if [ -n "$force_overwrite" ] ; then
        force_overwrite="--replacefiles"
    fi


    __epm_check_if_src_rpm $files

    # --replacepkgs: Install the Package Even If Already Installed
    local replacepkgs="$(__epm_get_replacepkgs $files)"
    sudocmd rpm -Uvh $replacepkgs $(subst_option dryrun --test) $force $noscripts $nodeps $files $force_overwrite && return
    local RES=$?

    __epm_check_if_rpm_already_installed $force $replacepkgs $noscripts $nodeps $files && return

    # if run with --nodeps, do not fallback on hi level
    [ -n "$nodeps" ] && return $RES

    # fallback to install names

    # separate second output
    info

    case $PMTYPE in
        yum-rpm|dnf-rpm|dnf5-rpm)
            YUMOPTIONS=--nogpgcheck
            # use install_names
            ;;
        zypper-rpm)
            ZYPPEROPTIONS=$(__use_zypper_no_gpg_checks)
            # use install_names
            ;;
        urpm-rpm)
            URPMOPTIONS=--no-verify-rpm
            # use install_names
            ;;
        *)
            # use install_names
            ;;
    esac

    epm_install_names $files
    return

}

# File bin/epm-ipfs:

IPFS_DHASH_PEER_ID="12D3KooWLDKZGAgD5v4gvgtXbCwxPV9aeRnhQyigSMW9gfKdY4xC"
IPFS_DHASH_ADDRS='["/ip4/91.232.225.49/tcp/4001", "/ip4/91.232.225.49/udp/4001/quic-v1", "/ip6/2a03:5a00:c:20::49/tcp/4001", "/ip6/2a03:5a00:c:20::49/udp/4001/quic-v1"]'

IPFS_USER="ipfs"
IPFS_HOME="/var/lib/ipfs"
IPFS_SERVICE="ipfs"

epm_ipfs_help()
{
    message "epm ipfs - manage IPFS node for epm
Usage: epm ipfs [start|stop|status|help]
"
    get_help HELPCMD $SHAREDIR/epm-ipfs
}

__epm_ipfs_check_installed()
{
    if ! is_command ipfs ; then
        info 'IPFS (kubo) is not installed. Installing...'
        epm play kubo || fatal 'Failed to install kubo'
    fi
}

__epm_ipfs_init_repo()
{
    if [ ! -d "$IPFS_HOME/.ipfs" ] ; then
        info "Initializing IPFS repository in $IPFS_HOME ..."
        sudocmd mkdir -p "$IPFS_HOME"
        sudocmd chown "$IPFS_USER:$IPFS_USER" "$IPFS_HOME"
        sudocmd su - "$IPFS_USER" -s /bin/sh -c "IPFS_PATH=$IPFS_HOME/.ipfs ipfs init" || fatal 'Failed to initialize IPFS repository'
    fi
}

__epm_ipfs_configure_peering()
{
    local current_peers
    current_peers="$(su - "$IPFS_USER" -s /bin/sh -c "IPFS_PATH=$IPFS_HOME/.ipfs ipfs config Peering.Peers" 2>/dev/null)" || return 1

    if echo "$current_peers" | grep -q "$IPFS_DHASH_PEER_ID" ; then
        info 'Peering with dhash.ru is already configured'
        return 0
    fi

    info 'Configuring peering with dhash.ru ...'
    sudocmd su - "$IPFS_USER" -s /bin/sh -c "IPFS_PATH=$IPFS_HOME/.ipfs ipfs config --json Peering.Peers '[{\"ID\": \"$IPFS_DHASH_PEER_ID\", \"Addrs\": $IPFS_DHASH_ADDRS}]'" || return 1
}

__epm_ipfs_start()
{
    __epm_ipfs_check_installed
    __epm_ipfs_init_repo
    __epm_ipfs_configure_peering
    sudocmd serv "$IPFS_SERVICE" on
}

__epm_ipfs_stop()
{
    sudocmd serv "$IPFS_SERVICE" off
}

__epm_ipfs_status()
{
    if ! is_command ipfs ; then
        info 'IPFS (kubo) is not installed'
        return 1
    fi

    docmd serv "$IPFS_SERVICE" status
    echo
    if ipfs swarm peers 2>/dev/null | grep -q "$IPFS_DHASH_PEER_ID" ; then
        info 'Peering with dhash.ru: connected'
    else
        info 'Peering with dhash.ru: not connected'
    fi
}

epm_ipfs()
{
    local cmd="$1"
    shift

    case "$cmd" in
        start|on)                    # HELPCMD: install kubo if needed, configure peering and start IPFS service
            __epm_ipfs_start
            ;;
        stop|off)                    # HELPCMD: stop IPFS service
            __epm_ipfs_stop
            ;;
        status)                      # HELPCMD: show IPFS service status and peering info
            __epm_ipfs_status
            ;;
        -h|--help|help|"")
            epm_ipfs_help
            ;;
        *)
            fatal "Unknown command '$cmd'. Run 'epm ipfs help' for usage."
            ;;
    esac
}

# File bin/epm-kernel_update:


EFI=$(a="" bootctl -p 2>/dev/null)
sdboot_loader_id=$(a="" bootctl status 2>/dev/null | grep -oP '(?<=id: ).*') #'

if [ -f "$EFI/loader/entries/$sdboot_loader_id" ]; then
    entry_file="$EFI/loader/entries/$sdboot_loader_id"
    options="options"
    bootloader="systemd"
elif [ -f "/etc/sysconfig/grub2" ]; then
    entry_file="/etc/sysconfig/grub2"
    options="GRUB_CMDLINE_LINUX_DEFAULT="
    bootloader="grub"
elif [ -f "/etc/default/grub" ]; then
    entry_file="/etc/default/grub"
    options="GRUB_CMDLINE_LINUX_DEFAULT="
    bootloader="grub"
elif [ -f "$EFI/refind_linux.conf" ]; then
    entry_file="$EFI/refind_linux.conf"
    options="Boot with standard options"
    bootloader="refind"
elif [ -f "$EFI/limine.conf" ]; then
    entry_file="$EFI/limine.conf"
    options="kernel_cmdline:"
    bootloader="limine"
fi

epm_kernel_update()
{

case $1 in
    '--list-kernel-options' )
        assure_root
        kernel_options_list
        return ;;

    '--add-kernel-options')
        assure_root
        shift
        kernel_options_add "$@"
        return ;;

    '--remove-kernel-options')
        assure_root
        shift
        kernel_options_remove "$@"
        return ;;

    '--used-kflavour' )
        used_kflavour
        [ -n "$verbose" ] && info 'You used $USED_KFLAVOUR kernel kflavour' || echo "$USED_KFLAVOUR"
        return ;;

    '--check-run-kernel' )
        assure_root
        check_run_kernel
        return ;;
esac

    warmup_bases

    # change default kernel only, without update
    case " $* " in
        *" --set-default "*)
            ;;
        *)
            update_repo_if_needed
            info "Updating system kernel to the latest version..."
            ;;
    esac

    case $BASEDISTRNAME in
    "alt")
        # list kernels even without installed ones
        # install the explicitly requested kernel (epm install kernel-image-6.12)
        case " $* " in
            *" -l "*|*" --list "*|*" -h "*|*" --help "*|*" -t "*|*" --type "*|*" -r "*|*" --release "*)
                ;;
            *)
                if ! __alt_has_installed_kernels ; then
                    info "No installed kernel packages, skipping update"
                    return
                fi
                ;;
        esac
        epm_alt_update_kernel "$@"
        return ;;
    esac

    case $PMTYPE in
    dnf-rpm|dnf5-rpm)
        docmd epm install kernel
        ;;
    apt-*)
        message "Skipping: kernel package will update during dist-upgrade"
        ;;
    *)
        fatal 'Have no suitable command for $PMTYPE in epm_kernel_update()'
        ;;
    esac
}

kernel_options_list () {
    if [ "$bootloader" = "refind" ] ; then
        grep "^\"$options\"" "$entry_file" | sed 's/^\"'"$options"'" //' | sed 's/\s*$//' | tr ' ' '\n'
    elif [ "$bootloader" = "limine" ]; then
        echo "=== All kernel command lines in Limine config ==="
        grep "^[[:space:]]*$options" "$entry_file" | while read -r line; do
            echo "$line" | sed "s/^[[:space:]]*${options}[[:space:]]*//" | tr ' ' '\n'
            echo "---"
        done
    else
        grep "^$options" "$entry_file" | sed 's/^"'$options'" //' | sed 's/\s*$//' | tr ' ' '\n'
    fi
}

kernel_options_add () {
    for search_string in "$@"; do
        if grep -qF "$search_string" "$entry_file"; then
            echo "The string '$search_string' is already present in $entry_file"
        else
            echo "The string '$search_string' is not present in $entry_file"
            echo "Updating $entry_file"
            if [ "$bootloader" = "systemd" ]; then
                sed -i "/^$options/ s~\$~ $search_string~" "$entry_file"
            elif [ "$bootloader" = "limine" ]; then
                sed -i "/^[[:space:]]*$options/ s~\$~ $search_string~" "$entry_file"
            else
                sed -i "s|\(^$options[\"']\)\(.*\)\([\"']\)|\1\2 $search_string\3|" "$entry_file"
            fi
            echo "Added '$search_string' to the kernel boot parameters in $entry_file"
        fi
    done
}

kernel_options_remove() {
    for remove_string in "$@"; do
        if grep -qF "$remove_string" "$entry_file"; then
            echo "Removed '$remove_string' from the kernel parameters in $entry_file"
            if [ "$bootloader" = "limine" ]; then
                sed -i "/^[[:space:]]*$options/ s~ $remove_string~~g" "$entry_file"
            else
                sed -i "s~ $remove_string~~g" "$entry_file"
            fi
        else
            echo "The string '$remove_string' is not present in $entry_file"
        fi
    done
}

used_kflavour () {
    if [ $(uname -r | grep "def") ] ; then
        USED_KFLAVOUR=$(uname -r | awk -F'-' '{print $2 "-" $3}')
    else
        USED_KFLAVOUR=$(uname -r | awk -F'-' '{print $2}')
    fi
}

check_run_kernel() {
    used_kflavour
    if ls /boot | grep -E "^vmlinuz-[0-9]+\.[0-9]+(\.[0-9]+)?-${USED_KFLAVOUR}-alt[0-9]*" | sort -Vr | head -n 1 | grep -q "$(uname -r)"; then
        echo "The newest installed ${USED_KFLAVOUR} kernel is running."
        return 0
    else
        echo "The system has a newer ${USED_KFLAVOUR} kernel. You can reboot to run it."
        return 1
    fi
}

# File bin/epm-list:

epm_list_help()
{
    message 'epm list - list packages
Usage: epm list [options] [package]|[TASK]
'
    get_help HELPOPT $SHAREDIR/epm-list
    get_help HELPCMD $SHAREDIR/epm-list
}

epm_list()
{
    local option="$1"

    if [ -z "$1" ] ; then
        # locally installed packages by default
        epm_list_installed "$@"
        return
    fi

    shift

    case "$option" in
        -h|--help)                # HELPOPT: show this help
            epm_list_help
            return
            ;;
        --available)              # HELPOPT: list only available packages
            epm_list_available "$@"
            return
            ;;
        --installed)              # HELPOPT: list only installed packages
            epm_list_installed "$@"
            return
            ;;
        --upgradable)             # HELPOPT: list only upgradable packages
            epm_list_upgradable "$@"
            return
            ;;
        --programs)               # HELPOPT: list packages that have GUI (.desktop files)
            epm_programs "$@"
            return
            ;;
        TASK)                     # HELPCMD: list packages from ALT task (e.g., 404628 or task/404628)
            ;;
        *)
            # check if it's a task number (e.g., 404628 or task/404628)
            if is_taskarg "$option" ; then
                local task="$(get_tasknumber_from_arg "$option")"
                [ -n "$task" ] || fatal "Can't extract task number from '$option'"
                get_task_packages "$task"
                return
            fi
            fatal 'Unknown option $option, use epm list --help to get info'
            ;;
    esac

    epm_list_help >&2
    fatal "Run with appropriate option"
}

# File bin/epm-list_available:


__aptcyg_print_full()
{
    #showcmd apt-cyg show
    local VERSION=$(a= apt-cyg show "$1" | grep -m1 "^version: " | sed -e "s|^version: ||g")
    echo "$1-$VERSION"
}

__fo_pfn()
{
    grep -v "^$" | grep -- "$pkg_filenames"
}

epm_list_available()
{

    if [ -n "$1" ] ; then
        # list --available with args is the same as search
        epm_search "$@"
        return
    fi

    # use cache we got during epm update
    # TODO: update from this place if obsoleted
    if [ -n "$short" ] && [ -z "$update" ] ; then
        if [ -s $epm_vardir/available-packages ] ; then
            cat $epm_vardir/available-packages
            return
        elif [ -n "$direct" ] ; then
            # don't go in long retrieving if --direct is used
            return
        fi
    fi


case $PMTYPE in
    apt-dpkg)
        warmup_dpkgbase
        ;;
    apt-rpm)
        warmup_rpmbase
        ;;
esac

case $PMTYPE in
    apt-*)
        # TODO: use apt list
        set_aptcache
        if [ -n "$short" ] ; then
            docmd $APTCACHE search . | sed -e "s| .*||g"
        else
            docmd $APTCACHE search .
        fi
        ;;
    apm-rpm)
        # TODO: --format json?
        CMD="apm system list --limit 100000"
        ;;
    dnf-*|dnf5-*)
        warmup_rpmbase
        if [ -n "$short" ] ; then
            docmd $DNFCMD list --available | sed -e "s| .*||g"
        else
            docmd $DNFCMD list --available
        fi
        ;;
    yum-*)
        warmup_rpmbase
        if [ -n "$short" ] ; then
            docmd yum list available | sed -e "s| .*||g"
        else
            docmd yum list available
        fi
        ;;
    packagekit)
        # see for filter list: pkcon get-filters
        # TODO: implement --short
        docmd pkcon get-packages -p | sed -e "s| (.*||g" -e "s|.* ||"
        ;;
    snappy)
        docmd snappy find .
        ;;
    snap)
        docmd snap find .
        ;;
    pacman)
        if [ -n "$short" ] ; then
            docmd pacman -Slq
        else
            docmd pacman -Sl
        fi
        ;;
    appget)
        docmd appget search .
        ;;
    winget)
        docmd winget search .
        ;;
    emerge)
        docmd eix --world
        ;;
    termux-pkg)
        docmd pkg list-all
        ;;
    npackd)
        CMD="npackdcl list"
        ;;
    eopkg)
        CMD="eopkg list-available"
        ;;
    stplr)
        CMD="stplr list"
        ;;
    pisi)
        CMD="pisi list-available"
        ;;
    choco)
        CMD="choco search ."
        ;;
    slackpkg)
        CMD="slackpkg search ."
        ;;
    homebrew)
        docmd brew search .
        ;;
    opkg)
        CMD="opkg list-available"
        ;;
    apk)
        CMD="apk list --available"
        ;;
    nix)
        CMD="nix-env -qaP"
        ;;
    xbps)
        CMD="xbps-query -l -R"
        showcmd $CMD
        if [ -n "$short" ] ; then
            $CMD | sed -e "s|^ii ||g" -e "s| .*||g" -e "s|\(.*\)-.*|\1|g" | __fo_pfn
        else
            $CMD | sed -e "s|^ii ||g" -e "s| .*||g" | __fo_pfn
        fi
        return 0
        ;;
    *)
        fatal 'Have no suitable query command for $PMTYPE'
        ;;
esac

if [ -n "$CMD" ] ; then
    docmd $CMD | __fo_pfn
fi

}

# File bin/epm-list_installed:


__aptcyg_print_full()
{
    #showcmd apt-cyg show
    local VERSION=$(a= apt-cyg show "$1" | grep -m1 "^version: " | sed -e "s|^version: ||g")
    echo "$1-$VERSION"
}

__fo_pfn()
{
    grep -v "^$" | grep -- "$*"
}

epm_list_installed()
{
    local CMD

case $PMTYPE in
    *-dpkg)
        warmup_dpkgbase
        if [ -n "$short" ] ; then
            docmd dpkg-query -W --showformat="\${db:Status-Abbrev}\${Package}\n" "$@" | grep "^.i" | sed -e "s|^.. ||g" | __fo_pfn "$@"
        else
            docmd dpkg-query -W --showformat="\${db:Status-Abbrev}\${Package}-\${Version}:\${Architecture} - \${binary:Summary}\n" "$@" | grep "^.i" | sed -e "s|^.. ||g" | __fo_pfn "$@"
        fi
        return ;;
    *-rpm)
        warmup_rpmbase
        if [ -n "$short" ] ; then
            docmd rpm -qa --queryformat "%{name}\n" "$@" | __fo_pfn "$@"
        else
            docmd rpm -qa --queryformat "%{name}-%{version}-%{release} - %{summary}\n" "$@" | __fo_pfn "$@"
        fi
        return ;;
    packagekit)
        docmd pkcon get-packages --filter installed
        ;;
    snappy)
        CMD="snappy info"
        ;;
    snap)
        docmd snap list 2>/dev/null | tail -n +2 | awk '{print $1"-"$2" - "$4}' | __fo_pfn "$@"
        return
        ;;
    flatpak)
        docmd flatpak list --app --columns=application,version,name 2>/dev/null | awk -F'\t' '{print $1"-"$2" - "$3}' | __fo_pfn "$@"
        return
        ;;
    emerge)
        CMD="qlist -I -C"
        # print with colors for console output
        isatty && CMD="qlist -I"
        ;;
    pkgsrc)
        docmd pkg_info | sed -e "s| .*||g" | __fo_pfn "$@"
        return ;;
    pkgng)
        docmd pkg info 2>/dev/null | sed -e "s| | - |" | __fo_pfn "$@"
        return ;;
    pacman)
        LC_ALL=C docmd pacman -Qi "$@" 2>/dev/null | awk '/^Name/{name=$3} /^Version/{ver=$3} /^Description/{$1=$2=""; desc=$0} /^$/{print name"-"ver" -"desc}' | __fo_pfn "$@"
        return
        ;;
    npackd)
        CMD="npackdcl list --status=installed"
        # TODO: use search if pkg_filenames is not empty
        ;;
    conary)
        CMD="conary query"
        ;;
    eopkg)
        docmd eopkg list-installed 2>/dev/null | __fo_pfn "$@"
        return
        ;;
    stplr)
        CMD="stplr list --installed"
        ;;
    pisi)
        docmd pisi list-installed 2>/dev/null | __fo_pfn "$@"
        return
        ;;
    choco)
        CMD="choco list"
        ;;
    slackpkg)
        CMD="ls -1 /var/log/packages/"
        ;;
    homebrew)
        docmd brew list | xargs -n1 echo
        ;;
    opkg)
        docmd opkg list-installed 2>/dev/null | __fo_pfn "$@"
        return
        ;;
    apk)
        docmd apk list --installed 2>/dev/null | sed -e "s| \[installed\]||g" | __fo_pfn "$@"
        return
        ;;
    nix)
        docmd nix-env -q --description 2>/dev/null | sed -e "s|  *| - |" | __fo_pfn "$@"
        return
        ;;
    tce)
        CMD="ls -1 /usr/local/tce.installed"
        ;;
    guix)
        CMD="guix package -I"
        ;;
    appget)
        CMD="appget list"
        ;;
    winget)
        CMD="winget list"
        ;;
    termux-pkg)
        docmd pkg list-installed 2>/dev/null | sed -e "s|/[^ ]* | - |" | __fo_pfn "$@"
        return
        ;;
    xbps)
        docmd xbps-query -l 2>/dev/null | sed -e "s|^ii ||g" -e "s| \+| - |" | __fo_pfn "$@"
        return 0
        ;;
    android)
        docmd pm list packages | sed -e "s|^package:||g" | __fo_pfn "$@"
        return
        ;;
    aptcyg)
        # TODO: fix this slow way
        for i in $(docmd apt-cyg list "$@") ; do
            __aptcyg_print_full $i
        done
        return
        ;;
    *)
        fatal 'Have no suitable query command for $PMTYPE'
        ;;
esac

docmd $CMD | __fo_pfn "$@"

}

# File bin/epm-list_upgradable:


__aptcyg_print_full()
{
    #showcmd apt-cyg show
    local VERSION=$(a= apt-cyg show "$1" | grep -m1 "^version: " | sed -e "s|^version: ||g")
    echo "$1-$VERSION"
}

__fo_pfn()
{
    grep -v "^$" | grep -- "$pkg_filenames"
}




__parse_upgradable()
{

    [ -n "$verbose" ] && cat && return
    sed -rn 's/^([^ ]*) \[([^@]*)@[^]]*] \(([^ @]*)[ @].*/\1: \2 -> \3/p' | sed 's/:[a-zA-Z][^ ]*//g'
}


epm_list_upgradable()
{

case $PMTYPE in
    apt-rpm)
        warmup_dpkgbase
        if [ -n "$short" ] ; then
            docmd epm upgrade --dry-run | grep "^Inst " | sed -e "s|^Inst ||" -e "s| .*||g"
        else
            docmd epm upgrade --dry-run | grep "^Inst " | sed -e "s|^Inst ||" | __parse_upgradable
        fi
        ;;
    apt-dpkg)
        warmup_dpkgbase
        if [ -n "$short" ] ; then
            docmd apt list --upgradable | sed -e "s|/.*||g"
        else
            docmd apt list --upgradable
        fi
        ;;
    dnf-*|dnf5-*|yum-*)
        warmup_rpmbase
        if [ -n "$short" ] ; then
            docmd $DNFCMD check-update | sed -e "s| .*||g"
        else
            docmd $DNFCMD check-update
        fi
        ;;
    pacman)
        if [ -n "$short" ] ; then
            docmd pacman -Quq
        else
            docmd pacman -Qu
        fi
        ;;
    yay)
        if [ -n "$short" ] ; then
            docmd yay -Quaq
        else
            docmd pacman -Qua
        fi
        ;;
    zypper)
        docmd zypper list-updates --all
        ;;
    snap)
        docmd snap refresh --list
        ;;
    winget)
        docmd winget upgrade
        ;;
    pisi)
        docmd pisi list-upgrades
        ;;
    *)
        fatal 'Have no suitable query command for $PMTYPE'
        ;;
esac

if [ -n "$CMD" ] ; then
    docmd $CMD | __fo_pfn
fi

}

# File bin/epm-mark:


__alt_mark_hold_package()
{
        local pkg="$1"
        showcmd "echo \"RPM::Hold {\"^$pkg\";};\" > /etc/apt/apt.conf.d/hold-$pkg.conf"
        echo "RPM::Hold {\"^$pkg\";};" | sudorun tee "/etc/apt/apt.conf.d/hold-$pkg.conf" >/dev/null
}

__alt_test_glob()
{
    echo "$*" | grep -q "\.[*?]" && warning "Only glob symbols * and ? are supported. Don't use regexp here!"
}

__resolve_hold_packages()
{
    local i pkg installed='' names=''
    case "$BASEDISTRNAME:$PMTYPE" in
        alt:apt-rpm|alt:apm-rpm) __alt_test_glob "$*" ;;
    esac
    for i in "$@" ; do
        if is_wildcard "$i" ; then
            [ -n "$installed" ] || installed="$(epm qa --short)" || return 1
            for pkg in $installed ; do
                case "$pkg" in
                    $i) echo "$pkg" ;;
                esac
            done
            continue
        fi
        names="$names $i"
    done
    [ -n "$names" ] || return 0
    resolve_installed_packages $names
}

__alt_mark_unhold()
{
    # TODO: do more long checking via apt
    local pkg pkglist
    local i
    __alt_test_glob "$*"
    for i in "$@" ; do
        # unhold all providers of a virtual name, or the name itself for removed packages
        pkglist="$(__get_installed_packages "$i")"
        [ -n "$pkglist" ] || pkglist="$i"
        for pkg in $pkglist ; do
            sudocmd rm -fv /etc/apt/apt.conf.d/hold-$pkg.conf
        done
    done
}

__alt_mark_showhold()
{
    grep -h "RPM::Hold" /etc/apt/apt.conf.d/hold-*.conf 2>/dev/null | sed -e 's|RPM::Hold {"^\(.*\)";};|\1|'
}

__dnf_assure_versionlock()
{
    [ "$PMTYPE" = "dnf5-rpm" ] && return
    epm assure /etc/dnf/plugins/versionlock.conf 'dnf-command(versionlock)'
}

__dnf_versionlock_names()
{
    if [ "$PMTYPE" = "dnf5-rpm" ] ; then
        sed -n 's|^Package name: ||p'
        return
    fi
    sed -e 's|\.\*$||' | grep -v " " | filter_pkgnames_to_short
}

__dnf_is_supported_versionlock()
{
    [ "$PMTYPE" = "dnf5-rpm" ] && return
    [ -f /etc/dnf/plugins/versionlock.conf ]
}

epm_mark_hold()
{
    local resolved
    resolved="$(__resolve_hold_packages "$@")" || return 1
    [ -n "$resolved" ] || return 1
    __epm_mark_hold_resolved $resolved
}

__epm_mark_hold_resolved()
{
case "$BASEDISTRNAME:$PMTYPE" in
    "alt:apt-rpm"|"alt:apm-rpm")
        local pkg
        for pkg in "$@" ; do
            __alt_mark_hold_package "$pkg" || return 1
        done
        return 0
        ;;
esac

case $PMTYPE in
    apt-dpkg)
        sudocmd apt-mark hold "$@"
        ;;
    dnf-rpm|dnf5-rpm)
        __dnf_assure_versionlock
        sudocmd $DNFCMD versionlock add "$@"
        ;;
    zypper-rpm)
        sudocmd zypper al "$@"
        ;;
    emerge)
        info "Check /etc/portage/package.mask"
        ;;
    pacman)
        info "Manually: edit /etc/pacman.conf modifying IgnorePkg array"
        ;;
    *)
        fatal 'Have no suitable command for $PMTYPE in epm_mark_hold()'
        ;;
esac

}


epm_mark_unhold()
{

case "$BASEDISTRNAME:$PMTYPE" in
    "alt:apt-rpm"|"alt:apm-rpm")
        __alt_mark_unhold "$@"
        exit
        ;;
esac

local resolved
resolved="$(resolve_installed_packages "$@")" || return 1
[ -n "$resolved" ] || return 1
set -- $resolved

case $PMTYPE in
    apt-dpkg)
        sudocmd apt-mark unhold "$@"
        ;;
    dnf-rpm|dnf5-rpm)
        __dnf_assure_versionlock
        sudocmd $DNFCMD versionlock delete "$@"
        ;;
    zypper-rpm)
        sudocmd zypper rl "$@"
        ;;
    emerge)
        info "Check /etc/portage/package.mask (package.unmask)"
        ;;
    pacman)
        info "Manually: edit /etc/pacman.conf removing package from IgnorePkg line"
        ;;
    *)
        fatal 'Have no suitable command for $PMTYPE'
        ;;
esac

}


epm_mark_showhold()
{

case "$BASEDISTRNAME:$PMTYPE" in
    "alt:apt-rpm"|"alt:apm-rpm")
        __alt_mark_showhold "$@"
        exit
        ;;
esac

case $PMTYPE in
    apt-dpkg)
        docmd apt-mark showhold "$@"
        ;;
    dnf-rpm|dnf5-rpm)
        # there is no hold entries without versionlock
        __dnf_is_supported_versionlock || return 0
        __dnf_assure_versionlock
        if [ -n "$short" ] ; then
            docmd $DNFCMD versionlock list "$@" | __dnf_versionlock_names
        else
            docmd $DNFCMD versionlock list "$@"
        fi
        ;;
    zypper-rpm)
        docmd zypper ll "$@"
        ;;
    emerge)
        cat /etc/portage/package.mask
        ;;
    pacman)
        cat /etc/pacman.conf
        ;;
    *)
        fatal 'Have no suitable command for $PMTYPE in epm_mark_showhold()'
        ;;
esac

}

epm_mark_checkhold()
{
case $PMTYPE in
    dnf-rpm|dnf5-rpm)
        # there is no hold entries without versionlock
        __dnf_is_supported_versionlock || return 1
        __dnf_assure_versionlock
        docmd $DNFCMD versionlock list | __dnf_versionlock_names | grep -q "^$1$"
        return
        ;;
esac

epm_mark_showhold | grep -q "^$1$"

}


epm_mark_auto()
{

local resolved
resolved="$(resolve_installed_packages "$@")" || return 1
[ -n "$resolved" ] || return 1
set -- $resolved

case "$BASEDISTRNAME:$PMTYPE" in
    "alt:apt-rpm"|"alt:apm-rpm")
        sudocmd apt-mark auto "$@"
        exit
        ;;
esac

case $PMTYPE in
    apt-dpkg)
        sudocmd apt-mark auto "$@"
        ;;
    dnf-rpm)
        sudocmd $DNFCMD $(subst_option non_interactive -y) mark remove "$@"
        ;;
    dnf5-rpm)
        sudocmd $DNFCMD $(subst_option non_interactive -y) mark dependency "$@"
        ;;
    pacman)
            sudocmd pacman -D --asdeps "$@"
        ;;
    emerge)
            sudocmd emerge --oneshot "$@"
        ;;
    *)
        fatal 'Have no suitable command for $PMTYPE in epm_mark_auto()'
        ;;
esac

}


epm_mark_manual()
{

local resolved
resolved="$(resolve_installed_packages "$@")" || return 1
[ -n "$resolved" ] || return 1
set -- $resolved

case "$BASEDISTRNAME:$PMTYPE" in
    "alt:apt-rpm"|"alt:apm-rpm")
        sudocmd apt-mark manual "$@"
        exit
        ;;
esac

case $PMTYPE in
    apt-dpkg)
        sudocmd apt-mark manual "$@"
        ;;
    dnf-rpm)
        sudocmd $DNFCMD $(subst_option non_interactive -y) mark install "$@"
        ;;
    dnf5-rpm)
        sudocmd $DNFCMD $(subst_option non_interactive -y) mark user "$@"
        ;;
    pacman)
            sudocmd pacman -D --asexplicit "$@"
        ;;
    emerge)
            sudocmd emerge --select "$@"
        ;;
    *)
        fatal 'Have no suitable command for $PMTYPE'
        ;;
esac

}


epm_mark_weak()
{

local resolved
resolved="$(resolve_installed_packages "$@")" || return 1
[ -n "$resolved" ] || return 1
set -- $resolved

case $PMTYPE in
    dnf5-rpm)
        sudocmd $DNFCMD $(subst_option non_interactive -y) mark weak "$@"
        ;;
    *)
        # apt considers weak dependency as automatically installed
        info 'There is no weak dependency mark for $PMTYPE, mark as automatically installed'
        epm_mark_auto "$@"
        ;;
esac

}

__epm_dnf_installed_by_reason()
{
    a='' LC_ALL=C $DNFCMD -q repoquery --installed --qf '%{name}|%{reason}\n' 2>/dev/null | \
        awk -F'|' -v reasons="$*" 'BEGIN { n = split(reasons, r, ",") } { for (i = 1; i <= n; i++) if ($2 == r[i]) print $1 }' | sort -u
}

epm_mark_showweak()
{

case $PMTYPE in
    dnf-rpm|dnf5-rpm)
        __epm_dnf_installed_by_reason "Weak Dependency"
        ;;
    apt-rpm|apm-rpm)
        # dnf5 on ALT writes 2 to AUTOINSTALLED rpm tag for weak dependencies
        a='' rpm -qa --qf '%{NAME} %{AUTOINSTALLED}\n' 2>/dev/null | awk '$2 == 2 { print $1 }' | sort -u
        ;;
    *)
        fatal 'Have no suitable command for $PMTYPE in epm_mark_showweak()'
        ;;
esac

}

epm_mark_showauto()
{

case "$BASEDISTRNAME:$PMTYPE" in
    "alt:apt-rpm"|"alt:apm-rpm")
        sudocmd apt-mark showauto "$@"
        exit
        ;;
esac

case $PMTYPE in
    apt-dpkg)
        sudocmd apt-mark showauto "$@"
        ;;
    dnf-rpm|dnf5-rpm)
        # apt considers weak dependency as automatically installed too
        __epm_dnf_installed_by_reason "Dependency,Weak Dependency"
        ;;
    *)
        fatal 'Have no suitable command for $PMTYPE in epm_mark_showauto()'
        ;;
esac

}

epm_mark_showmanual()
{

case "$BASEDISTRNAME:$PMTYPE" in
    "alt:apt-rpm"|"alt:apm-rpm")
        sudocmd apt-mark showmanual "$@"
        exit
        ;;
esac

case $PMTYPE in
    apt-dpkg)
        sudocmd apt-mark showmanual "$@"
        ;;
    dnf-rpm|dnf5-rpm)
        docmd $DNFCMD -q repoquery --qf '%{name}\n' --userinstalled
        ;;
    *)
        fatal 'Have no suitable command for $PMTYPE in epm_mark_showmanual'
        ;;
esac

}

__epm_exclude_apply()
{
    [ -n "$exclude" ] || return 0
    __epm_exclude_holdlist=""
    # Save the handler before applying holds, including a possible partial failure.
    __epm_exclude_prev_handler="$(trap -p EXIT | sed -n "s/^trap -- '\(.*\)' EXIT$/\1/p")"
    # Track each provider separately so a partial failure can be rolled back.
    local i packages
    if ! packages="$(set -f; __resolve_hold_packages $exclude)" ; then
        warning "Can't resolve excluded packages: $exclude; transaction cancelled"
        return 1
    fi
    # An unmatched exclude glob leaves nothing to hold.
    [ -n "$packages" ] || return 0
    for i in $packages ; do
        if epm_mark_checkhold "$i" ; then
            info "Package $i is already on hold, skipping"
        else
            info "Putting package $i on hold ..."
            if ! ( __epm_mark_hold_resolved "$i" ) ; then
                warning "Can't put excluded package $i on hold; transaction cancelled"
                __epm_exclude_restore
                return 1
            fi
            __epm_exclude_holdlist="$__epm_exclude_holdlist $i"
        fi
    done
    __epm_exclude_holdlist="$(strip_spaces "$__epm_exclude_holdlist")"
    [ -n "$__epm_exclude_holdlist" ] || return 0
    # Chain the previous EXIT handler.
    trap '__epm_exclude_restore; '"$__epm_exclude_prev_handler" EXIT
    trap '__epm_exclude_restore; exit 1' INT TERM
}

__epm_exclude_restore()
{
    [ -n "$__epm_exclude_holdlist" ] || return 0
    local i
    for i in $__epm_exclude_holdlist ; do
        info "Removing hold from package $i ..."
        ( epm_mark_unhold "$i" )
    done
    __epm_exclude_holdlist=""
    # restore previous trap
    trap - INT TERM
    if [ -n "$__epm_exclude_prev_handler" ] ; then
        trap "$__epm_exclude_prev_handler" EXIT
    else
        trap - EXIT
    fi
}

epm_mark_help()
{
    message "mark is the interface for marking packages"
            get_help HELPOPT $SHAREDIR/epm-mark
            get_help HELPCMD $SHAREDIR/epm-mark
    message '
Examples:
  epm mark hold mc
  epm mark manual mc
'
}

epm_mark()
{
    local CMD="$1"
    [ -n "$CMD" ] && shift
    case "$CMD" in
    ""|"-h"|"--help"|help)               # HELPOPT: help
        epm_mark_help
        ;;
    hold)                             # HELPCMD: mark the given package(s) as held back
        epm_mark_hold "$@"
        ;;
    unhold)                           # HELPCMD: unset the given package(s) as held back
        epm_mark_unhold "$@"
        ;;
    showhold)                         # HELPCMD: print the list of packages on hold
        epm_mark_showhold "$@"
        ;;
    checkhold)                        # HELPCMD: return true if the package is on hold
        epm_mark_checkhold "$@"
        ;;
    auto|remove)                      # HELPCMD: mark the given package(s) as automatically installed
        epm_mark_auto "$@"
        ;;
    manual|install)                   # HELPCMD: mark the given package(s) as manually installed
        epm_mark_manual "$@"
        ;;
    weak)                             # HELPCMD: mark the given package(s) as weak dependency (auto for apt)
        epm_mark_weak "$@"
        ;;
    showweak)                         # HELPCMD: print the list of packages installed as weak dependency
        epm_mark_showweak "$@"
        ;;
    showauto)                         # HELPCMD: print the list of automatically installed packages
        epm_mark_showauto "$@"
        ;;
    showmanual)                       # HELPCMD: print the list of manually installed packages
        epm_mark_showmanual "$@"
        ;;
    *)
        fatal 'Unknown command $ epm mark $CMD in epm_mark()'
        ;;
esac

}

# File bin/epm-moo:

epm_moo()
{

    local figlet cowsay docmd
    epm assure figlet && figlet="figlet"
    epm assure cowsay cowsay-soft && cowsay="cowsay"

    [ -n "$verbose" ] && docmd="docmd"
    [ -n "$figlet" ] && $docmd $figlet "EPM"
    [ -n "$cowsay" ] && $docmd $cowsay "EPM from Etersoft"
    [ -n "$figlet" ] && $docmd $figlet "Etersoft"

}

# File bin/epm-optimize:

__repack_rpm_base()
{
    assure_exists db_dump
    assure_exists db_load
    cd /var/lib/rpm || fatal
    mv Packages Packages.BACKUP || fatal
    # mask dependencies with a=
    a='' db_dump Packages.BACKUP | a='' db_load Packages || fatal
    rm Packages.BACKUP
}

epm_optimize()
{

[ -z "$*" ] || fatal "No arguments are allowed here"

case $PMTYPE in
    *-rpm)
        #__repack_rpm_base
        #rm -f /var/lib/rpm/__db*
        a= rpm --rebuilddb
        ;;
    *)
        fatal 'Have no suitable command for $PMTYPE in epm_optimize()'
        ;;
esac

}

# File bin/epm-pack:


[ -n "$EPM_PACK_SCRIPTS_DIR" ] || EPM_PACK_SCRIPTS_DIR="$CONFIGDIR/pack.d"


get_pack_script()
{
    local packscript="$1"
    is_abs_path "$packscript" || packscript="$EPM_PACK_SCRIPTS_DIR/$1.sh"
    echo "$packscript"
}

has_pack_script()
{
    local packscript="$(get_pack_script "$1")"
    [ -f "$packscript.rpmnew" ] && warning 'There is .rpmnew file ${packscript}.rpmnew. The pack script can be outdated.'
    [ -s "$packscript" ]
}


__epm_pack_run_handler()
{
    local packname="$1"
    local tarname="$2"
    local packversion="$3"
    local url="$4"
    local checksum="$5"
    shift 5
    returntarname=''

    if [ -n "$checksum" ] ; then
        print_sha256sum --checksum "$checksum" $tarname
    else
        print_sha256sum "$checksum" $tarname
    fi

    local packscript="$(get_pack_script "$packname")"
    has_pack_script "$packscript" || return

    # copy source file to pack working directory so pack scripts can freely rename it
    if [ -f "$tarname" ] && [ "$(dirname "$tarname")" != "$(pwd)" ] ; then
        __epm_repack_copy "$tarname" "$(pwd)/$(basename "$tarname")"
        tarname="$(pwd)/$(basename "$tarname")"
    fi

    # a file to keep filename of generated tarball
    filefortarname="$(pwd)/filefortarname"

    [ "$PROGDIR" = "/usr/bin" ] && SCPATH="$PATH" || SCPATH="$PROGDIR:$PATH"
    local bashopt=''
    [ -n "$debug" ] && bashopt='-x'
    #info "Running $($script --description 2>/dev/null) ..."
    # TODO: add url info here
    showcmd $packscript "$tarname" "$filefortarname" "$packversion" "$url" "$@"
    local staged_input=''
    if [ -f "$tarname" ] && [ "$(dirname "$tarname")" = "$PWD" ] ; then
        staged_input="$tarname"
    fi
    ( unset BASH_ENV ; unset EPMCURDIR ; export PATH=$SCPATH ; export HOME=$(pwd) ;
      EPM_PACK_STAGED_INPUT="$staged_input" $CMDSHELL $bashopt $packscript "$tarname" "$filefortarname" "$packversion" "$url" "$@") || fatal
    returntarname="$(cat "$filefortarname")" || fatal 'pack script $packscript didn'\''t set tarname'
    [ -n "$returntarname" ] || fatal 'pack script $packscript returned no artifacts'

    local i
    for i in $returntarname ; do
        [ -s "$i" ] || fatal 'pack script for $packname returned a non-existent file $i'
    done

    return 0
}

__epm_pack()
{
    local packname="$1"
    local packversion="$3"
    local URL="$4"
    local checksum="$5"

    # fills returntarname with packed tar
    __epm_pack_run_handler "$@" || fatal 'Can'\''t find pack script for packname $packname'

    if [ -n "$download_only" ] ; then
        mv $returntarname "$EPMCURDIR"
        return
    fi

    # TODO: merge eepm.yaml here (common with $returntarname.eepm.yaml)
    # add upstream_url: $URL too

    # note: this repack related code here for follow reasons:
    #  * repack by default if we have repack rule
    #  * get repacked files
    #  * install (repacked) files
    # the most replacement is epm repack [--install] or epm install [--repack]

    local pkgnames='' artifact artifacts="$returntarname"
    local dorepack repack_artifacts=''
    for artifact in $artifacts ; do
        dorepack='--repack'
        __epm_split_by_pkg_type "$PKGFORMAT" "$artifact" && dorepack=''
        [ -z "$norepack" ] && __epm_check_repack_rule "$artifact" && dorepack='--repack'
        [ -n "$repack" ] && dorepack='--repack'

        if [ -n "$dorepack" ] ; then
            repack_artifacts="${repack_artifacts:+$repack_artifacts }$artifact"
        else
            pkgnames="${pkgnames:+$pkgnames }$artifact"
        fi
    done

    # Repack together so recipes can resolve dependencies within the set.
    if [ -n "$repack_artifacts" ] ; then
        [ -n "$EPM_REPACK_VERSION" ] || EPM_REPACK_VERSION="$packversion"
        __epm_repack $repack_artifacts || fatal "Can't repack $repack_artifacts"
        [ -n "$repacked_pkgs" ] || fatal "Can't repack $repack_artifacts"
        pkgnames="${pkgnames:+$pkgnames }$repacked_pkgs"
    fi

    if [ -n "$install" ] ; then
        docmd epm install $pkgnames
        return
    fi

    # we need put result in the cur dir
    mv -v $pkgnames "$EPMCURDIR" || fatal

    local i
    for i in $artifacts ; do
        [ -r "$i.eepm.yaml" ] && mv -v "$i.eepm.yaml" "$EPMCURDIR"
    done

    return 0
}

__list_all_pack_rules()
{
    cd $EPM_PACK_SCRIPTS_DIR || fatal
    for i in *.sh ; do
       local name=$(basename $i .sh)
       startwith "$name" "common" && continue
       echo "$name"
    done
    cd - >/dev/null
}

epm_pack_help()
{
    message 'epm pack - create rpm package from files
Usage: epm pack [options] <packname> <tar|url|dir> [version]'
    echo ''
    echog 'Options:'
    get_help HELPOPT $SHAREDIR/epm-pack
    message '
Arguments:
    <packname>            - pack script name
    <dir>                 - create tarball from the dir
    <url>                 - download tar from url
    [version]             - force version for unversioned sources
'
}


epm_pack()
{

case "$1" in
    -h|--help)                     # HELPOPT: show this help
        epm_pack_help
        return
        ;;
    --list)                        # HELPOPT: list all available pack scripts
        __list_all_pack_rules
        return
        ;;
    --install)                     # HELPOPT: install after pack result
        ;;
    --repack)                      # HELPOPT: force repack even if package can be installed without it
        ;;
    --download-only)               # HELPOPT: save pack result and exit
        ;;
    --save-only)                   # HELPOPT: save repacked packages and exit (default)
        ;;
    "")
        fatal "Missed pack rule. run with --help to get help."
        ;;
esac

    local tmpdir
    tmpdir="$(mktemp -d --tmpdir=$BIGTMPDIR)" || fatal
    remove_on_exit "$tmpdir"

    local packname="$1"
    local tarname="$2"
    local packversion="$3"
    local checksum="$4"
    local url=''
    shift 4

    if is_url "$tarname"; then
        url="$tarname"
        pkg_urls="$tarname"
        cd $tmpdir || fatal

        __download_pkg_urls
        pkg_urls=

        [ -n "$pkg_files" ] || fatal 'Can'\''t download $tarname'
        tarname="$(realpath "$pkg_files")"
    elif [ -d "$tarname" ] ; then
        tarname="$(realpath "$tarname")"
    elif [ -s "$tarname" ] ; then
        # get full path for real name
        tarname="$(realpath "$tarname")"
    else
        # just pass name
        true
    fi

    cd $tmpdir || fatal
    __epm_pack "$packname" "$tarname" "$packversion" "$url" "$checksum" "$@"

}

# File bin/epm-packages:


__epm_packages_help()
{
    message "Print installed packages"
    message "Options:"
    get_help HELPOPTIONS $SHAREDIR/epm-packages
    message '
Examples:
  epm qa --short
  epm packages --sort
  epm packages --sort=size
  epm packages --last
'
}

__epm_packages_sort()
{

case $PMTYPE in
    *-rpm)
        # FIXME: space with quotes problems, use point instead
        warmup_rpmbase
        if [ -n "$short" ] ; then
            docmd rpm -qa --queryformat "%{size}@%{name}\n" "$@" | sed -e "s|@| |g" | sort -n -k1 -r
        else
            docmd rpm -qa --queryformat "%{size}@%{name}-%{version}-%{release}\n" "$@" | sed -e "s|@| |g" | sort -n -k1 -r
        fi
        ;;
    *-dpkg)
        warmup_dpkgbase
        if [ -n "$short" ] ; then
            docmd dpkg-query -W --showformat="\${Installed-Size}@\${Package}\n" "$@" | sed -e "s|@| |g" | sort -n -k1 -r
        else
            docmd dpkg-query -W --showformat="\${Installed-Size}@\${Package}-\${Version}:\${Architecture}\n" "$@" | sed -e "s|@| |g" | sort -n -k1 -r
        fi
        ;;
    *)
        fatal 'Sorted package list function is not implemented for $PMTYPE'
        ;;
esac
}

__epm_packages_last()
{
case $PMTYPE in
    *-rpm)
        # FIXME: space with quotes problems, use point instead
        warmup_rpmbase
        docmd rpm -qa --last
        ;;
    pacman)
        assure_exists expac
        docmd expac --timefmt='%Y-%m-%d %T' '%l\t%n %v' | sort | tail -200 | nl
        ;;
    *)
        fatal "Last package list function is not implemented for $PMTYPE"
        ;;
esac
}

__aptcyg_print_full()
{
    #showcmd apt-cyg show
    local VERSION=$(a= apt-cyg show "$1" | grep -m1 "^version: " | sed -e "s|^version: ||g")
    echo "$1-$VERSION"
}

__fo_pfn()
{
    grep -v "^$" | grep -- "$*"
}

epm_packages()
{
    local CMD

    case "$1" in
        -h|--help|help)  # HELPOPTIONS: help
            __epm_packages_help
            return
            ;;
        --sort=size|--sort)   # HELPOPTIONS: list package(s) by size, most
            __epm_packages_sort
            return
            ;;
        --last|--sort=time)   # HELPOPTIONS: list package(s) by install time, most
            __epm_packages_last
            return
            ;;
        --short)              # HELPOPTIONS: print out short package names
            # for help entry only
            ;;
        "")
            ;;
        *)
            opt="$1"
            fatal 'Unknown option $opt. Use epm packages --help to get help.'
    esac

case $PMTYPE in
    *-dpkg)
        warmup_dpkgbase
        if [ -n "$short" ] ; then
            docmd dpkg-query -W --showformat="\${db:Status-Abbrev}\${Package}\n" "$@" | grep "^.i" | sed -e "s|^.. ||g" | __fo_pfn "$@"
        else
            docmd dpkg-query -W --showformat="\${db:Status-Abbrev}\${Package}-\${Version}:\${Architecture} - \${binary:Summary}\n" "$@" | grep "^.i" | sed -e "s|^.. ||g" | __fo_pfn "$@"
        fi
        return ;;
    *-rpm)
        warmup_rpmbase
        if [ -n "$short" ] ; then
            docmd rpm -qa --queryformat "%{name}\n" "$@" | __fo_pfn "$@"
        else
            docmd rpm -qa --queryformat "%{name}-%{version}-%{release} - %{summary}\n" "$@" | __fo_pfn "$@"
        fi
        return ;;
    packagekit)
        docmd pkcon get-packages --filter installed
        ;;
    snappy)
        CMD="snappy info"
        ;;
    snap)
        if [ -n "$short" ] ; then
            docmd snap list 2>/dev/null | tail -n +2 | awk '{print $1}' | __fo_pfn "$@"
        else
            docmd snap list 2>/dev/null | tail -n +2 | awk '{print $1"-"$2" - "$4}' | __fo_pfn "$@"
        fi
        return
        ;;
    flatpak)
        if [ -n "$short" ] ; then
            docmd flatpak list --app --columns=application 2>/dev/null | __fo_pfn "$@"
        else
            docmd flatpak list --app --columns=application,version,name 2>/dev/null | awk -F'\t' '{print $1"-"$2" - "$3}' | __fo_pfn "$@"
        fi
        return
        ;;
    emerge)
        CMD="qlist -I -C"
        # print with colors for console output
        isatty && CMD="qlist -I"
        ;;
    pkgsrc)
        docmd pkg_info | sed -e "s| .*||g" | __fo_pfn "$@"
        return ;;
    pkgng)
        if [ -n "$short" ] ; then
            docmd pkg info 2>/dev/null | sed -e "s| .*||g" -e "s|-[0-9].*||g" | __fo_pfn "$@"
        else
            docmd pkg info 2>/dev/null | sed -e "s| | - |" | __fo_pfn "$@"
        fi
        return ;;
    pacman)
        if [ -n "$short" ] ; then
            docmd pacman -Q "$@" 2>/dev/null | sed -e "s| .*||g" | __fo_pfn "$@"
        else
            LC_ALL=C docmd pacman -Qi "$@" 2>/dev/null | awk '/^Name/{name=$3} /^Version/{ver=$3} /^Description/{$1=$2=""; desc=$0} /^$/{print name"-"ver" -"desc}' | __fo_pfn "$@"
        fi
        return
        ;;
    npackd)
        CMD="npackdcl list --status=installed"
        # TODO: use search if pkg_filenames is not empty
        ;;
    conary)
        CMD="conary query"
        ;;
    eopkg)
        if [ -n "$short" ] ; then
            docmd eopkg list-installed 2>/dev/null | sed -e "s| .*||g" | __fo_pfn "$@"
        else
            docmd eopkg list-installed 2>/dev/null | __fo_pfn "$@"
        fi
        return
        ;;
    stplr)
        CMD="stplr list --installed"
        ;;
    pisi)
        if [ -n "$short" ] ; then
            docmd pisi list-installed 2>/dev/null | sed -e "s| .*||g" | __fo_pfn "$@"
        else
            docmd pisi list-installed 2>/dev/null | __fo_pfn "$@"
        fi
        return
        ;;
    choco)
        CMD="choco list"
        ;;
    slackpkg)
        CMD="ls -1 /var/log/packages/"
        if [ -n "$short" ] ; then
            # FIXME: does not work for libjpeg-v8a
            # TODO: remove last 3 elements (if arch is second from the last?)
            # FIXME this hack
            docmd ls -1 /var/log/packages/ | sed -e "s|-[0-9].*||g" | sed -e "s|libjpeg-v8a.*|libjpeg|g" | __fo_pfn "$@"
            return
        fi
        ;;
    homebrew)
        docmd brew list | xargs -n1 echo
        ;;
    opkg)
        if [ -n "$short" ] ; then
            docmd opkg list-installed 2>/dev/null | awk '{print $1}' | __fo_pfn "$@"
        else
            docmd opkg list-installed 2>/dev/null | __fo_pfn "$@"
        fi
        return
        ;;
    apk)
        if [ -n "$short" ] ; then
            docmd apk list --installed 2>/dev/null | sed -e "s|-[0-9].*||g" | __fo_pfn "$@"
        else
            docmd apk list --installed 2>/dev/null | sed -e "s| \[installed\]||g" | __fo_pfn "$@"
        fi
        return
        ;;
    nix)
        if [ -n "$short" ] ; then
            docmd nix-env -q 2>/dev/null | sed -e "s|-[0-9].*||g" | __fo_pfn "$@"
        else
            docmd nix-env -q --description 2>/dev/null | sed -e "s|  *| - |" | __fo_pfn "$@"
        fi
        return
        ;;
    tce)
        CMD="ls -1 /usr/local/tce.installed"
        ;;
    guix)
        CMD="guix package -I"
        ;;
    appget)
        CMD="appget list"
        ;;
    winget)
        CMD="winget list"
        ;;
    termux-pkg)
        if [ -n "$short" ] ; then
            docmd pkg list-installed 2>/dev/null | sed -e "s|/.*||g" | __fo_pfn "$@"
        else
            docmd pkg list-installed 2>/dev/null | sed -e "s|/[^ ]* | - |" | __fo_pfn "$@"
        fi
        return
        ;;
    xbps)
        if [ -n "$short" ] ; then
            docmd xbps-query -l 2>/dev/null | sed -e "s|^ii ||g" -e "s| .*||g" -e "s|\(.*\)-.*|\1|g" | __fo_pfn "$@"
        else
            docmd xbps-query -l 2>/dev/null | sed -e "s|^ii ||g" -e "s| \+| - |" | __fo_pfn "$@"
        fi
        return 0
        ;;
    android)
        docmd pm list packages | sed -e "s|^package:||g" | __fo_pfn "$@"
        return
        ;;
    aptcyg)
        if [ -z "$short" ] ; then
            # TODO: fix this slow way
            for i in $(docmd apt-cyg list "$@") ; do
                __aptcyg_print_full $i
            done
            return
        fi
        CMD="apt-cyg list"
        ;;
    *)
        fatal 'Have no suitable query command for $PMTYPE'
        ;;
esac

docmd $CMD | __fo_pfn "$@"

}

# File bin/epm-play:


__check_installed_app()
{
    [ -s $epm_vardir/installed-app ] || return 1
    grep -q -- "^$1\$" $epm_vardir/installed-app
}

__save_installed_app()
{
    [ -d "$epm_vardir" ] || return 0
    __check_installed_app "$1" && return 0
    set_sudo
    echo "$1" | sudorun tee -a $epm_vardir/installed-app >/dev/null
}

__remove_installed_app()
{
    [ -s $epm_vardir/installed-app ] || return 0
    local i
    set_sudo
    for i in $* ; do
        sudorun sed -i "/^$i$/d" $epm_vardir/installed-app
    done
    return 0
}


__is_repo_play_app_installed()
{
    local app="$1"
    local list_file="$CONFIGDIR/repo-play-apps.list"
    [ -s "$list_file" ] || return 1
    grep -q "^$app$" "$list_file" || return 1
    # App is in the repo list — check if its package is actually installed
    local pkg
    pkg="$(__run_script "$app" --package-name </dev/null 2>/dev/null)"
    [ -n "$pkg" ] && epm status --installed "$pkg" </dev/null
}

__is_app_installed()
{
    __run_script "$1" --installed "$2" && return 0
    # Fallback: check if app is repo-installed (listed in repo-play-apps.list)
    __is_repo_play_app_installed "$1"
}


__get_app_package()
{
    if [ "$PKGFORMAT" = "deb" ] ; then
        local pkgname
        pkgname="$(grep -oP "^PKGNAME=[\"']*\K[^\"']+" "$psdir/$1.sh")" && echo "$pkgname" | tr "[:upper:]" "[:lower:]" && return
    else
        grep -oP "^PKGNAME=[\"']*\K[^\"']+" "$psdir/$1.sh" && return
    fi
    # fallback if PKGNAME is not set directly
    __run_script "$1" --package-name "$2" "$3" 2>/dev/null
}

__get_resolved_app_package()
{
    local basepkgname
    local productalt
    local pkglist="$2"

    #if [ "$BASEDISTRNAME" != "alt" ] ; then
    #    __get_app_package "$1"
    #    return
    #fi

    basepkgname="$(grep -oP "^BASEPKGNAME=[\"']*\K[^\"']+" "$psdir/$1.sh")"
    # lithium construct PKGNAME
    [ -z "$basepkgname" ] && __get_app_package "$1" && return # || fatal "Missed both PKGNAME and BASEPKGNAME in the play script $1."

    # Check exact base package name first
    grep -o -m1 -E "^$basepkgname[ $]" $pkglist && return

    # If PRODUCTALT is defined, check only those specific alternatives
    productalt="$(grep -oP "^PRODUCTALT=[\"']*\K[^\"']+" "$psdir/$1.sh")"
    if [ -n "$productalt" ] ; then
        local alt
        for alt in $productalt ; do
            [ "$alt" = "''" ] && continue
            grep -o -m1 -E "^$basepkgname-$alt[ $]" $pkglist && return
        done
    else
        # Fallback: match any suffix (for scripts without PRODUCTALT)
        grep -o -m1 -E "^$basepkgname-[a-z0-9-]*[ $]" $pkglist && return
    fi
}

__list_all_packages()
{
    local name
    local arch="$SYSTEMARCH"

    for name in $(__get_fast_short_list_app $arch) ; do
        __get_app_package $name
    done
}

__print_targeted_packages()
{
    if [ "$PKGFORMAT" = "deb" ] ; then
        tr "[:upper:]" "[:lower:]" <"$1"
        return
    fi
    cat "$1"
}

__list_app_packages_table()
{
    local pkglist="$1"
    local arch="$SYSTEMARCH"
    local IGNOREi586

    local tmplist
    tmplist="$(mktemp)" || fatal
    remove_on_exit $tmplist

    local tmplist1
    tmplist1="$(mktemp)" || fatal
    remove_on_exit $tmplist1

    [ "$arch" = "x86_64" ] && IGNOREi586='NoNo' || IGNOREi586='i586-'

    __get_fast_short_list_app $arch | LC_ALL=C sort -k1,1 >$tmplist
    find $psdir -maxdepth 1 -name '*.sh' ! -type l | xargs grep -l -E "^SUPPORTEDARCHES=(''|\"\"|.*\<$arch\>)" | xargs grep -oP "^PKGNAME=[\"']*\K[^\"']+"  | sed -e "s|.*/\(.*\).sh:|\1 |" | grep -v -E "(^$IGNOREi586|^common|#.*$)" | LC_ALL=C sort -k1,1 >$tmplist1
    # tmplist - app
    # tmplist1 - app package
    __print_targeted_packages $tmplist1 | LC_ALL=C join -j 1 -a 1 $tmplist - | while read -r app package ; do
        [ -n "$package" ] || package="$(__get_resolved_app_package $app $pkglist </dev/null)"
        [ -n "$package" ] || continue # fatal "Missed package for $app"
        echo "$package $app"
    done
}


__list_app_packages_table_old()
{
    local name
    local arch="$SYSTEMARCH"
    for name in $(__get_fast_short_list_app $arch) ; do
        local pkg
        for pkg in $(__get_app_package $name) ; do
            echo "$pkg $name"
            # check only first package
            break
        done
    done
}

__get_all_rpm_repacked_packages()
{
    FORMAT="%{Name} %{Version} %{Packager}\n"
    a= rpmquery --queryformat "$FORMAT" -a | grep "EPM <support@e"
}

__get_rpm_skiprepack_packages()
{
    local pkg line
    FORMAT="%{Name} %{Version} %{Packager}\n"
    grep -l "^SKIPREPACK=" $psdir/*.sh 2>/dev/null | xargs -r grep -ohP "^PKGNAME=[\"']*\K[^\"' ]+" | LC_ALL=C sort -u | while read -r pkg ; do
        line="$(a= rpmquery --queryformat "$FORMAT" "$pkg" 2>/dev/null)" || continue
        # skip the package installed from the distro repo
        epm status --thirdparty "$pkg" </dev/null >/dev/null 2>&1 || continue
        echo "$line"
    done
}

__get_all_rpm_play_packages()
{
    __get_all_rpm_repacked_packages
    __get_rpm_skiprepack_packages
}

__filter_by_repacked_rpm_packages()
{
    local i
    local tapt="$1"
    local pkglist="$2"

    LC_ALL=C join -11 -21 $tapt $pkglist | uniq

    # rpm on Fedora/CentOS no more print missed packages to stderr
    # get supported packages list and print lines with it
    #for i in $(epm query --short $(cat $tapt | cut -f1 -d" ") 2>/dev/null) ; do
    #    grep "^$i " $tapt
    #done
}

__filter_by_installed_packages()
{
    local i
    local tapt="$1"
    local pkglist="$2"

    # get intersect between full package list and available packages table
    LC_ALL=C join -11 -21 $tapt $pkglist | uniq | while read -r package app ; do
        if epm status --repacked "$package" </dev/null || epm status --thirdparty "$package" </dev/null  ; then
            echo "$package $app"
        fi
    done
}

__get_installed_table()
{
    local i
    local tapt
    tapt="$(mktemp)" || fatal
    remove_on_exit $tapt

    local pkglist
    pkglist="$(mktemp)" || fatal
    remove_on_exit $pkglist

    if [ "$PKGFORMAT" = "rpm" ] ; then
        # repacked packages (fast, by Packager) and vendor packages of SKIPREPACK apps
        __get_all_rpm_play_packages | LC_ALL=C sort -u >$pkglist
        __list_app_packages_table $pkglist | LC_ALL=C sort -u >$tapt
        __filter_by_repacked_rpm_packages $tapt $pkglist
    else
        epm --short packages | LC_ALL=C sort -u >$pkglist
        __list_app_packages_table $pkglist | LC_ALL=C sort -u >$tapt
        __filter_by_installed_packages $tapt $pkglist
    fi

    rm -f $tapt
    rm -f $pkglist
}

__get_repo_installed_apps()
{
    local found_apps="$1"
    local list_file="$CONFIGDIR/repo-play-apps.list"
    [ -s "$list_file" ] || return
    local app
    while read -r app ; do
        [ -n "$app" ] || continue
        [ "${app#\#}" != "$app" ] && continue
        echo "$found_apps" | grep -q "^$app$" && continue
        __is_repo_play_app_installed "$app" </dev/null 2>/dev/null && echo "$app"
    done <"$list_file"
}

__list_installed_app()
{
    # get all installed packages and convert it to a apps list
    local apps
    apps="$(__get_installed_table | cut -f2 -d" ")"
    [ -n "$apps" ] && echo "$apps"
    __get_repo_installed_apps "$apps"
}

__list_installed_packages()
{
    # get all installed packages
    __get_installed_table | cut -f1 -d" "
}


__epm_play_list_installed()
{
    local i
    local arch="$SYSTEMARCH"
    if [ -n "$short" ] ; then
        for i in $(__list_installed_app) ; do
            # skip hidden apps
            local desc="$(__get_app_description $i $arch)"
            [ -n "$desc" ] || continue
            echo "$i"
        done
        exit
    fi
    [ -n "$quiet" ] || echo "Installed applications:"
    for i in $(__list_installed_app) ; do
        # skip hidden apps
        local desc="$(__get_app_description $i $arch)"
        [ -n "$desc" ] || continue
        [ -n "$quiet" ] || echo -n "  "
        printf "%-25s - %s\n" "$i" "$desc"
    done
}


epm_play_help()
{
    message '
Usage: epm play [options] [<app>]
Options:
    <app>                 - install <app>
    --remove <app>        - uninstall <app>
    --update [<app>|all]  - update <app> (or all installed apps) if there is new version
    --latest <app>        - forced to install the latest version of the application
    --print-url <app>     - print download URL for the app (do not install)
    --list                - list all installed apps
    --list-all            - list all available apps
    --search <pattern>    - search available apps by name or description
    --list-updates        - list installed apps that have available updates
    --list-scripts        - list all available scripts
    --short (with --list) - list names only
    --installed [<app>]   - check if the app is installed (list all installed apps without <app>)
    --ipfs <app>          - use IPFS for downloading
    --product-alternatives- list alternatives (use like epm play app=beta)

Extra options:
    --installed-version   - print installed version for the app
    --available-version   - print available version for the app
    --package-name        - print package name for the app
    --info                - print info about the app
    --list-installed-packages - print list of all packages installed via epm play
    --list-all-packages   - print list of all packages available via epm play

Examples:
    epm play --remove opera
    epm play yandex-browser = beta
    epm play telegram = beta
    epm play telegram = 4.7.1
    epm play --update all
'
}



__epm_play_update()
{
    local i RES
    local CMDUPDATE="$1"
    shift
    RES=0
    for i in $* ; do
        echo
        info 'Updating $i ...'
            if ! __is_app_installed "$i" ; then
                info 'Skipping $i: it is not installed via epm play'
                continue
            fi
            local pkgname="$(__get_app_package "$i")"
            if [ -n "$pkgname" ] && epm mark checkhold "$pkgname" 2>/dev/null ; then
                info "Skipping $i: package $pkgname is on hold"
                continue
            fi
        prescription="$i"
        if ! has_play_script $prescription ; then
            warning "Can't find executable play script for $prescription. Try epm play --remove $prescription if you don't need it anymore."
            RES=1
            continue
        fi
        __epm_play_run $prescription $CMDUPDATE || RES=$?
    done
    return $RES
}


__epm_play_install_one()
{
    local prescription="$1"
    shift

    if has_play_script "$prescription" ; then
        if [ -n "$print_url" ] ; then
            local result=0
            __epm_play_run "$prescription" --run "$@" || result=$?
            [ "$result" != 78 ] || echog 'The --print-url option is not supported for $prescription.' >&2
            return "$result"
        fi

        #__is_app_installed "$prescription" && info "$$prescription is already installed (use --remove to remove)" && exit 1
        __epm_play_run "$prescription" --run "$@" && __save_installed_app "$prescription" || fatal "There was some error during install the application."
    else
        local opsdir=$psdir
        psdir=$prsdir
        if ! has_play_script "$prescription" ; then
            psdir=$opsdir
            echo "Unknown app '$prescription'." >&2
            [ -n "$verbose" ] && echo "Checked in $opsdir and $prsdir" >&2
            local selected
            selected="$(__epm_play_suggest_similar_apps "$prescription")"
            if [ -n "$selected" ] ; then
                info "Installing selected: $selected"
                __epm_play_install_one "$selected" "$@"
                return $?
            fi
            return 1
        fi
        if [ -n "$print_url" ] ; then
            echog 'The --print-url option is not supported for $prescription.' >&2
            return 78
        fi
        __epm_play_run "$prescription" --run "$@" || fatal "There was some error during run $prescription script."
    fi
}

__download_versions_list()
{
    local target="$1"
    local epmver="$(epm --short --version)"
    # use baseversion (strip last .N)
    epmver=$(echo "$epmver" | sed -e 's|\.[0-9]*$||')

    local URL
    for URL in "https://eepm.ru/releases/$epmver/app-versions" "https://eepm.ru/app-versions" ; do
        eget -q --force -O "$target" "$URL/epm-play-list-full.txt" && return
    done
    return 1
}

__get_installed_table_with_versions()
{
    local tapt
    tapt="$(mktemp)" || fatal
    remove_on_exit $tapt

    local pkglist
    pkglist="$(mktemp)" || fatal
    remove_on_exit $pkglist

    if [ "$PKGFORMAT" = "rpm" ] ; then
        # pkglist: pkg version packager
        __get_all_rpm_play_packages | LC_ALL=C sort -u >$pkglist
        __list_app_packages_table $pkglist | LC_ALL=C sort -u >$tapt
        # join gives: pkg app version packager
        LC_ALL=C join -11 -21 $tapt $pkglist | uniq | awk '{print $1, $2, $3}'
    else
        local verlist
        verlist="$(mktemp)" || fatal
        remove_on_exit $verlist

        local instpkgs
        instpkgs="$(mktemp)" || fatal
        remove_on_exit $instpkgs

        epm --short packages | LC_ALL=C sort -u >$pkglist
        __list_app_packages_table $pkglist | LC_ALL=C sort -u >$tapt
        __filter_by_installed_packages $tapt $pkglist | LC_ALL=C sort -k1,1 >$instpkgs

        # get versions for all installed packages
        dpkg-query -W -f='${Package} ${Version}\n' 2>/dev/null | LC_ALL=C sort -k1,1 >$verlist

        # join to add versions: pkg app version
        LC_ALL=C join -11 -21 $instpkgs $verlist | awk '{print $1, $2, $3}'
    fi

    rm -f $tapt $pkglist
}

__compare_versions()
{
    local latest="$1"
    local installed="$2"

    case "$PKGFORMAT" in
        rpm)
            if is_command rpmevrcmp ; then
                a= rpmevrcmp "$latest" "$installed"
            else
                a= rpm --eval "%{lua:print(rpm.vercmp('$latest', '$installed'))}"
            fi
            ;;
        deb)
            a= dpkg --compare-versions "$latest" gt "$installed" && echo "1" && return
            echo "0"
            ;;
        *)
            epm print compare version "$latest" "$installed" 2>/dev/null
            ;;
    esac
}

__list_available_updates()
{
    local installed_file latest_file joined_file
    installed_file="$(mktemp)" || fatal
    remove_on_exit $installed_file
    latest_file="$(mktemp -u)" || fatal
    remove_on_exit $latest_file
    joined_file="$(mktemp)" || fatal
    remove_on_exit $joined_file

    # Step 1: get installed packages with versions: pkg app installed_version
    __get_installed_table_with_versions | LC_ALL=C sort -k1,1 >$installed_file

    [ -s "$installed_file" ] || return 0

    # Step 2: download bulk versions list: pkg latest_version [release]
    __download_versions_list "$latest_file" || { warning "Can't download versions list" ; return 1 ; }
    [ -s "$latest_file" ] || { warning "Empty versions list" ; return 1 ; }

    # for deb, lowercase the package name field for case-insensitive join
    if [ "$PKGFORMAT" = "deb" ] ; then
        awk '{$1=tolower($1); print}' "$latest_file" | LC_ALL=C sort -k1,1 -o "$latest_file"
    else
        LC_ALL=C sort -k1,1 "$latest_file" -o "$latest_file"
    fi

    # Step 3: join on package name
    # installed_file: pkg app installed_version
    # latest_file: pkg latest_version [release]
    # result: pkg app installed_version latest_version [release]
    # Keep apps absent from the catalog: their target may come from an
    # installed driver (hplip-plugin, virtualbox-extpack).
    LC_ALL=C join -a1 -11 -21 "$installed_file" "$latest_file" >"$joined_file"

    # Step 4: compare versions and output updates
    local updates_found=0
    local header_printed
    local pkg app installed latest

    while read -r pkg app installed latest _ ; do
        [ -n "$pkg" ] || continue
        [ -n "$installed" ] || continue
        if grep -q '^get_target_version()' "$psdir/$app.sh" 2>/dev/null ; then
            latest="$(__run_script "$app" --available-version 2>/dev/null)" || continue
            [ -n "$latest" ] || continue
            # Ignore packaging epoch/release; the plugin must match its driver
            # after both upgrades and downgrades.
            local installed_target
            installed_target="$(epm print version for package "$pkg" 2>/dev/null | head -n1)"
            [ -n "$installed_target" ] || continue
            [ "$installed_target" != "$latest" ] || continue
        else
            [ -n "$latest" ] || continue
            [ "$(__compare_versions "$latest" "$installed")" = "1" ] || continue
        fi

        updates_found=1

        if [ -z "$quiet" ] && [ -z "$short" ] && [ -z "$header_printed" ] ; then
            echo "Applications with available updates:"
            header_printed=1
        fi

        if [ -n "$short" ] ; then
            echo "$app"
            continue
        fi

        if [ -n "$quiet" ] ; then
            printf "%s %s %s\n" "$app" "$installed" "$latest"
        else
            printf "  %-25s %s -> %s\n" "$app" "$installed" "$latest"
        fi

    done < "$joined_file"

    if [ "$updates_found" = "0" ] && [ -z "$short" ] && [ -z "$quiet" ] ; then
        echo "All installed applications are up to date."
    fi

    rm -f "$installed_file" "$latest_file" "$joined_file"
}


__epm_play_install()
{
   local i RES
   RES=0

   # Handle --installed flag when passed after app name (e.g., "epm play app --installed")
   local has_installed=0
   for i in $* ; do
       [ "$i" = "--installed" ] && has_installed=1 && break
   done

   if [ "$has_installed" = "1" ] ; then
       local RES=0
       while [ -n "$1" ] ; do
           [ "$1" = "--installed" ] && break
           __is_app_installed "$1" || RES=1
           shift
       done
       return $RES
   fi

   if [ -z "$print_url" ] ; then
       update_repo_if_needed
   fi

   # get all options
   options=''
   for i in  $* ; do
       case "$i" in
           --*)
               options="$options $i"
               ;;
       esac
   done

   while [ -n "$1" ] ; do
       case "$1" in
           --*)
               shift
               continue
               ;;
       esac
       local p="$1"
       local v=''
       local r=''
       # drop spaces (disable glob to protect *)
       set -f
       n="$(echo $2)"
       set +f
       if [ "$n" = "=" ] ; then
           v="$3"
           # split version-release (last - separates release)
           if echo "$v" | grep -q '-' ; then
               r="${v##*-}"
               v="${v%-*}"
           fi
           shift 3
       else
           shift
       fi
       __epm_play_install_one "$p" "$v" "$r" $options || RES=1
   done

   return $RES
}

__epm_play_download_ipfs_db()
{
    local target="$1"
    # use short version (3.4.5)
    local epmver="$(epm --short --version)"
    # use baseversion
    epmver=$(echo "$epmver" | sed -e 's|\.[0-9]*$||')

    local URL
    for URL in "https://eepm.ru/releases/$epmver/app-versions" "https://eepm.ru/app-versions" ; do
        info "Updating cached IPFS DB in $target from $URL/eget-ipfs-db.txt"
        docmd eget --timestamping -q -O "$target" "$URL/eget-ipfs-db.txt" && return
    done
}


__epm_play_initialize_ipfs()
{
    if [ ! -d "$epm_vardir" ] ; then
        warning "ipfs db dir $epm_vardir does not exist, skipping IPFS mode"
        return 1
    fi

    local eget_ipfs_db_local=$eget_ipfs_db

    # ensure local writable db exists
    if [ ! -r "$eget_ipfs_db_local" ] ; then
        sudorun touch "$eget_ipfs_db_local" >&2
        sudorun chmod -v a+rw "$eget_ipfs_db_local" >&2
    fi

    if [ -n "$EPM_IPFS_DB_UPDATE_SKIPPING" ] ; then
        # skip remote db download (for the source server that generates the db)
        export EGET_IPFS_DB="$eget_ipfs_db_local"
        return
    fi

    local eget_ipfs_db_remote=$epm_vardir/eget-ipfs-db-remote.txt

    # ensure remote cached db is writable
    if [ ! -w "$eget_ipfs_db_remote" ] ; then
        sudorun touch "$eget_ipfs_db_remote" >&2
        sudorun chmod -v a+rw "$eget_ipfs_db_remote" >&2
    fi

    # download remote db with timestamping (skip if not changed)
    __epm_play_download_ipfs_db "$eget_ipfs_db_remote" || warning "Can't update IPFS DB"

    # one-time migration: remove entries already in remote from the local db
    if [ -s "$eget_ipfs_db_remote" ] && [ -s "$eget_ipfs_db_local" ] ; then
        local cleaned
        cleaned=$(grep -vxFf "$eget_ipfs_db_remote" "$eget_ipfs_db_local")
        if [ -n "$cleaned" ] ; then
            echo "$cleaned" > "$eget_ipfs_db_local"
        else
            : > "$eget_ipfs_db_local"
        fi
    fi

    # eget reads from all files, writes new entries to the last one
    export EGET_IPFS_DB="$eget_ipfs_db_remote $eget_ipfs_db_local"
}

epm_play()
{
[ "$EPMMODE" = "package" -o "$EPMMODE" = "git" ] || fatal "epm play is not supported in single file mode"
local psdir="$(realpath $CONFIGDIR/play.d)"
local prsdir="$(realpath $CONFIGDIR/prescription.d)"

if [ -z "$1" ] ; then
    [ -n "$short" ] || [ -n "$quiet" ] || echo "Available applications (for current arch $DISTRARCH):"
    __epm_play_list $psdir
    exit
fi

local print_url=''
for opt in "$@" ; do
    if [ "$opt" = "--print-url" ] ; then
        print_url=1
        export EPM_OPTIONS="$EPM_OPTIONS --print-url"
        break
    fi
done

[ -z "$print_url" ] && [ "$ipfs" = "--ipfs" ] && __epm_play_initialize_ipfs


while [ -n "$1" ] ; do
if [ -n "$print_url" ] ; then
    case "$1" in
        --ipfs|--remove|--update|--upgrade)
            local option="$1"
            echog 'Cannot combine --print-url with $option.' >&2
            return 1
            ;;
    esac
fi
case "$1" in
    -h|--help)
        epm_play_help
        exit
        ;;

    --ipfs)
        shift
        [ "$ipfs" = "--ipfs" ] || __epm_play_initialize_ipfs
        ;;

    --remove)
        shift
        if [ -z "$1" ] ; then
            fatal "run --remove with 'all' or a project name"
        fi

        local list
        if [ "$1" = "all" ] ; then
            shift
            info "Retrieving list of installed apps ..."
            list="$(__list_installed_app)"
        else
            list="$*"
        fi

        __epm_play_remove $list
        exit
        ;;

    --update|--upgrade)
        shift
        # handle --latest/--force after --update
        while true ; do
            case "$1" in
                --latest) shift ; export latest="true" ;;
                --force)  shift ; force=1 ;;
                *) break ;;
            esac
        done
        local CMDUPDATE="--update"
        # check --force on common.sh side
        #[ -n "$force" ] && CMDUPDATE="--run"

        if [ -z "$1" ] ; then
            fatal "run --update with 'all' or a project name"
        fi

        local list
        if [ "$1" = "all" ] ; then
            shift
            info "Checking for available updates ..."
            list="$(short=1 __list_available_updates)" || fatal "Can't check for application updates"
            if [ -z "$list" ] ; then
                info "All installed applications are up to date."
                exit
            fi
            info "Apps to update: $(echo $list | wc -w)"
        else
            list="$*"
        fi

        __epm_play_update $CMDUPDATE $list
        exit
        ;;

    --installed)
        shift
        if [ -z "$1" ] ; then
            __epm_play_list_installed | __epm_colorize_search_output
            exit
        fi
        __is_app_installed "$1" "$2"
        #[ -n "$quiet" ] && exit
        exit
        ;;

    # internal options
    --installed-version|--available-version|--package-name|--product-alternatives|--info)
        __run_script "$2" "$1" "$3"
        exit
        ;;
    --list-installed-packages)
        __list_installed_packages
        exit
        ;;
    --list-all-packages)
        __list_all_packages
        exit
        ;;
    --list|--list-installed)
        __epm_play_list_installed
        exit
        ;;

    --full-list-all)
        [ -n "$short" ] || [ -n "$quiet" ] || echo "Available applications (for current arch $DISTRARCH):"
        __epm_play_list $psdir extra
        exit
        ;;

    --list-all)
        [ -n "$short" ] || [ -n "$quiet" ] || echo "Available applications (for current arch $DISTRARCH):"
        __epm_play_list $psdir
        [ -n "$quiet" ] || [ -n "$*" ] && exit
        echo
        #echo "Run epm play --help for help"
        epm_play_help
        exit
        ;;

    --search)
        shift
        [ -n "$1" ] || fatal "Search pattern is required"
        __epm_play_search "$1"
        exit
        ;;

    --list-scripts)
        [ -n "$short" ] || [ -n "$quiet" ] || echo "Run with a name of a play script to run:"
        __epm_play_list $prsdir
        exit
        ;;

    --list-updates|--list-upgradable)
        __list_available_updates
        exit
        ;;
    --latest)
        shift
        export latest="true"
        ;;
    --print-url)
        shift
        ;;
    -*)
        opt="$1"
        fatal 'Unknown option $opt'
        ;;
     *)
        break
        ;;
esac

done

__epm_play_install $(echo "$*" | sed -e 's|=| = |g')
}

# File bin/epm-play-common:


get_play_script()
{
    local playscript="$1"
    is_abs_path "$playscript" || playscript="$psdir/$1.sh"
    echo "$playscript"
}


has_play_script()
{
    local script="$(get_play_script "$1")"
    shift
    [ -f "$script.rpmnew" ] && warning 'There is .rpmnew file ${script}.rpmnew. The play script can be outdated.'
    [ -s "$script" ]
}


__run_script()
{
    local script="$(get_play_script "$1")"
    shift
    has_play_script "$script" || return

    local bashopt=''
    [ -n "$debug" ] && bashopt='-x'

    [ "$PROGDIR" = "/usr/bin" ] && SCPATH="$PATH" || SCPATH="$PROGDIR:$PATH"
    ( unset EPMCURDIR ; export PATH=$SCPATH ; $CMDSHELL $bashopt $script "$@" )
    return
}


__get_description_language()
{
    local locale
    locale="${LC_ALL:-${LC_MESSAGES:-${LANG:-}}}"

    case "$locale" in
        ''|C|C.*|POSIX|POSIX.*)
            return
            ;;
    esac

    printf '%s\n' "$locale" | LC_ALL=C sed -nE 's/^([a-z]{2,3})(_[A-Z]{2}|_[0-9]{3})?(\.[a-zA-Z0-9-]+)?(@[a-zA-Z0-9_-]+)?$/\1/p'
}

__select_app_descriptions()
{
    awk -v language="$(__get_description_language)" '
        function emit() {
            if (base != "")
                printf "%s\036%s\036%s\n", app, translated != "" ? translated : base, base
        }
        {
            separator = index($0, ":")
            file = substr($0, 1, separator - 1)
            if (file != previous) {
                emit()
                previous = file
                app = file
                sub(/^.*\//, "", app)
                sub(/\.sh$/, "", app)
                base = translated = ""
            }
            assignment = substr($0, separator + 1)
            separator = index(assignment, "=")
            field = substr(assignment, 1, separator - 1)
            if (field != "DESCRIPTION" && field != "DESCRIPTION_" language)
                next
            value = substr(assignment, separator + 1)
            quote = substr(value, 1, 1)
            if (quote != "\"" && quote != sprintf("%c", 39))
                next
            value = substr(value, 2)
            text = ""
            for (closing = 1; closing <= length(value); closing++) {
                character = substr(value, closing, 1)
                if (character == quote)
                    break
                # Only these escapes have special meaning inside double quotes.
                if (quote == "\"" && character == "\\" &&
                    substr(value, closing + 1, 1) ~ /^[\\"$`\\\\]$/)
                    character = substr(value, ++closing, 1)
                text = text character
            }
            if (closing > length(value) || substr(value, closing + 1) !~ /^[[:space:]]*(#.*)?$/)
                next
            value = text
            if (field == "DESCRIPTION") base = value
            else translated = value
        }
        END { emit() }
    '
}

__get_app_description()
{
    local arch="$2"
    local script="$psdir/$1.sh"
    #__run_script "$1" --description "$arch" 2>/dev/null
    #return
    if grep -q '^SUPPORTEDARCHES=.*\<'"$arch"'\>' "$script" || grep -q "^SUPPORTEDARCHES=[\"'][\"']$" "$script" || ! grep -q "^SUPPORTEDARCHES=" "$script" ; then
        grep -H '^DESCRIPTION' "$script" | __select_app_descriptions | cut -d "$(printf '\036')" -f2
    fi
}


__epm_play_run()
{
    local script="$(get_play_script "$1")"
    shift

    local addopt
    addopt="$dryrun $non_interactive"

    local bashopt=''
    [ -n "$debug" ] && bashopt='-x'
    #info "Running $($script --description 2>/dev/null) ..."
    [ "$PROGDIR" = "/usr/bin" ] && SCPATH="$PATH" || SCPATH="$PROGDIR:$PATH"
    showcmd $script "$@"
    ( export EPM_OPTIONS="$EPM_OPTIONS $addopt" export PATH=$SCPATH ; $CMDSHELL $bashopt $script "$@" )
}


__epm_play_remove()
{
    local prescription
    for prescription in $* ; do
        # run play script
        if has_play_script "$prescription" ; then
            __epm_play_run $prescription --remove
            __remove_installed_app "$prescription"
        else
            psdir=$prsdir
            has_play_script "$prescription" || fatal 'We have no idea how to remove $prescription (checked in $psdir and $prsdir)'
            __epm_play_run "$prescription" --remove || fatal "There was some error during run the script."
        fi
    done
}


__check_product_alt()
{
    grep -q -E "^PRODUCTALT=" $psdir/$1.sh
}

__get_fast_short_list_app()
{
    local arch="$1"
    [ -n "$arch" ] || fatal
    local IGNOREi586
    [ "$arch" = "x86_64" ] && IGNOREi586='NoNo' || IGNOREi586='i586-'
    # filter out symlinks (used as aliases) to avoid duplicates in listings
    find $psdir -maxdepth 1 -name '*.sh' ! -type l | xargs grep -L -E "^DESCRIPTION=(''|\"\")" | xargs grep -l -E "^SUPPORTEDARCHES=(''|\"\"|.*\<$arch\>)" | xargs basename -s .sh | grep -v -E "(^$IGNOREi586|^common)" | LC_ALL=C sort
}

__get_fast_int_list_app()
{
    local arch="$1"
    [ -n "$arch" ] || fatal
    local IGNOREi586
    [ "$arch" = "x86_64" ] && IGNOREi586='NoNo' || IGNOREi586='i586-'
    find "$psdir" -maxdepth 1 -name '*.sh' ! -type l | xargs -r grep -l -E "^SUPPORTEDARCHES=(''|\"\"|.*\\<$arch\\>)" | xargs -r grep -H '^DESCRIPTION' | __select_app_descriptions | grep -v -E "(^$IGNOREi586|^common)" | LC_ALL=C sort
}

__epm_play_suggest_similar_apps()
{
    local app="$1"
    local arch="$SYSTEMARCH"
    local count="${suggest_count:-7}"

    local list
    list="$(__get_fast_short_list_app $arch)"
    [ -z "$list" ] && return 1

    local similar
    if is_command fzf ; then
        [ -n "$verbose" ] && showcmd fzf -i -f "$app" >&2
        similar="$(echo "$list" | fzf -i -f "$app" 2>/dev/null | head -$count)"
    else
        # fallback: plain substring match (we are called inside $(), so print the hint to stderr)
        echog 'Install fzf package for interactive selection and suggestions.' >&2
        similar="$(echo "$list" | grep -i -F -- "$app" | head -$count)"
    fi
    [ -z "$similar" ] && return 1

    # Interactive selection if enabled (via config or --interactive flag)
    if [ -n "$suggest_interactive$interactive" ] && is_command fzf && inputisatty ; then
        local selected
        selected="$(echo "$similar" | fzf --prompt="$(eval_gettext "Select app"): " --height=10 --reverse)"
        if [ -n "$selected" ] ; then
            echo "$selected"
            return 0
        fi
        return 1
    fi

    # Non-interactive: just show suggestions (to stderr)
    echo "" >&2
    echog "Perhaps you meant:" >&2
    echo "$similar" | sed 's/^/  /' >&2
    return 1
}


__epm_play_list()
{
    local psdir="$1"
    local extra="$2"
    local i
    local RIFS="$(printf '\036')"
    local arch="$SYSTEMARCH"

    if [ -n "$short" ] && [ -z "$extra" ] ; then
        __get_fast_short_list_app $arch
        return
    fi
    if [ -n "$short" ] ; then
        for i in $(__get_fast_short_list_app $arch) ; do
            echo "$i"
            if __check_product_alt $i ; then
                for j in $(__run_script "$i" "--product-alternatives" </dev/null) ; do
                    echo "  $i=$j"
                done
            fi
        done
        return
    fi

    __get_fast_int_list_app $arch | while IFS="$RIFS" read -r app desc base; do
        if [ -n "$quiet" ] ; then
            printf "%s - %s\n" "$app" "$desc"
        else
            printf "  %-25s - %s\n" "$app" "$desc"
        fi
        if [ -n "$extra" ] && __check_product_alt $app ; then
            local j
            for j in $(__run_script "$app" "--product-alternatives" </dev/null) ; do
                if [ -n "$quiet" ] ; then
                    printf "%s - %s\n" "$app=$j" "$desc"
                else
                    printf "  %-25s - %s\n" "$app=$j" "$desc"
                fi
            done
        fi
    done
}


__epm_play_search()
{
    local pattern="$1"
    local arch="$SYSTEMARCH"
    local RIFS="$(printf '\036')"
    local list matches

    list="$(__get_fast_int_list_app $arch)"
    [ -n "$list" ] || return 0
    # Search separate name/description lines so regex anchors retain their meaning.
    matches="$(printf '%s\n' "$list" | awk -F "$RIFS" '{print $1 FS $2; print $1 FS $3}' | grep -i -- "$pattern" | cut -d "$RIFS" -f1)"
    printf '%s\n' "$list" | while IFS="$RIFS" read -r app desc base; do
        case "
$matches
" in
            *"
$app
"*) printf "  %-25s - %s\n" "$app" "$desc" ;;
        esac
    done
}

# File bin/epm-policy:


epm_policy()
{

warmup_bases

pkg_names=$(__epm_get_hilevel_name $pkg_names)

case $PMTYPE in
    apt-*)
        # FIXME: returns TRUE ever on missed package
        set_aptcache
        docmd $APTCACHE policy $pkg_names
        return
        ;;
esac

[ -n "$pkg_names" ] || fatal "Info: package name is missed"

case $PMTYPE in
    dnf-*|dnf5-*)
        docmd $DNFCMD info $pkg_names
        ;;
    yum-*)
        fatal "policy command is not implemented for yum"
        ;;
    packagekit)
        docmd pkcon resolve $pkg_names
        ;;
    apk)
        docmd apk policy $pkg_names
        ;;
    opkg)
        docmd opkg info $pkg_names
        ;;
    *)
        fatal 'Have no suitable command for $PMTYPE in epm_policy()'
        ;;
esac

}

# File bin/epm-prescription:


epm_prescription_help()
{
    message 'Usage: epm prescription [options] [receipt]'
    echo ''
    echog 'Options:'
    get_help HELPOPT $SHAREDIR/epm-prescription
    echo ''
    echog 'Commands:'
    get_help HELPCMD $SHAREDIR/epm-prescription
}

epm_prescription()
{

local psdir="$(realpath $CONFIGDIR/prescription.d)"

if [ "$1" = "--list-all" ] || [ -z "$*" ] ; then
    [ -n "$short" ] || [ -n "$quiet" ] || message "Run with a name of a prescription to run:"
    __epm_play_list $psdir
    exit
fi

while [ -n "$1" ] ; do
case "$1" in
    -h|--help)            # HELPOPT: show this help
        epm_prescription_help
        exit
        ;;
    --list-all)           # HELPOPT: list all available prescriptions
        ;;
    --remove)             # HELPOPT: remove installed prescription
        shift
        if [ -z "$1" ] ; then
            fatal "run --remove with receipt name"
        fi

        __epm_play_remove "$@"
        exit
        ;;
    receipt)              # HELPCMD: run the prescription
        ;;
    -*)
        opt="$1"
        fatal 'Unknown option $opt'
        ;;
     *)
        break
        ;;
esac
done

prescription="$1"
shift

has_play_script "$prescription" || fatal 'We have no idea how to play $prescription (checked in $psdir)'
__epm_play_run "$prescription" --run "$@" || fatal "There was some error during run the script."

}

# File bin/epm-print:

is_pkgfile()
{
     [ -f "$1" ] || return
     echo "$1" | grep -q "\.rpm$" && return
     echo "$1" | grep -q "\.deb$" && return
     return 1
}

rpm_query_package_format_field()
{
    local FORMAT="$1\n"
    shift
    local INSTALLED=""
    # if a file, add -p for get from rpm base
    if is_pkgfile "$1" ; then
        INSTALLED="-p"
    fi
    local out res
    out="$(a= rpmquery $INSTALLED --queryformat "$FORMAT" "$@")"
    res=$?
    if [ "$res" = "0" ] ; then
        echo "$out"
        return
    fi
    [ -n "$out" ] || return $res
    # rpm prints 'package NAME is not installed' to stdout for missing packages
    echo "$out" | grep -v -e "^package .* is not installed$" -e "^пакет .* не установлен$"
    return $res
}

rpm_query_package_field()
{
    local FORMAT="%{$1}"
    shift
    rpm_query_package_format_field "$FORMAT" "$@"
}

dpkg_query_package_format_field()
{
        local field="$1"
        shift
        if is_pkgfile "$1" ; then
            a= dpkg-deb --show --showformat="$field\n" "$@"
        else
            #a= dpkg -s "$1" | grep "^$field: " | sed -e "s|^$field: ||"
            a= dpkg-query -W --showformat="$field\n" -- "$@"
        fi
}

dpkg_query_package_field()
{
        local field="$1"
        shift
        #if [ -f "$1" ] ; then
        #    a= dpkg -I "$@" | grep "^.*$field: " | sed -e "s|^.*$field: ||"
        #else
            dpkg_query_package_format_field "\${$field}" "$@"
        #fi
}

__get_pmtype()
{
    local pkg="$1"
    local pmtype="$2"

    if ! is_pkgfile "$1" ; then
        echo "$pmtype"
        return
    fi

    case $(get_package_type "$pkg") in
        rpm)
            echo "fake-rpm"
            return
            ;;
        deb)
            echo "fake-dpkg"
            return
            ;;
    esac

    echo "$pmtype"
    return
}

query_package_field()
{
    local field="$1"
    shift
    local pmtype="$(__get_pmtype "$1" "$PMTYPE")"
    case $pmtype in
        *-dpkg)
            dpkg_query_package_field "$field" "$@"
            ;;
        *-rpm)
            rpm_query_package_field "$field" "$@"
            ;;
    esac
}


print_pkg_arch()
{
    local pmtype="$(__get_pmtype "$1" "$PMTYPE")"
    case $pmtype in
        *-dpkg)
            dpkg_query_package_field "Architecture" "$@" | sed -e "s|-.*||" -e "s|.*:||"
            ;;
        *-rpm)
            rpm_query_package_field "arch" "$@"
            ;;
    esac
}

print_pkg_version()
{
    local pmtype="$(__get_pmtype "$1" "$PMTYPE")"
    case $pmtype in
        *-dpkg)
            dpkg_query_package_field "Version" "$@" | sed -e "s|-.*||" -e "s|.*:||"
            ;;
        *-rpm)
            rpm_query_package_field "version" "$@"
            ;;
    esac
}

print_pkg_release()
{
    local pmtype="$(__get_pmtype "$1" "$PMTYPE")"
    case $pmtype in
        *-dpkg)
            dpkg_query_package_field "Version" "$@" | sed -e "s|.*-||"
            ;;
        *-rpm)
            rpm_query_package_field "release" "$@"
            ;;
    esac
}

print_pkg_version_release()
{
    local pmtype="$(__get_pmtype "$1" "$PMTYPE")"
    case $pmtype in
        *-dpkg)
            dpkg_query_package_field "Version" "$@" | sed -e "s|.*:||"
            ;;
        *-rpm)
            rpm_query_package_format_field "%{version}-%{release}" "$@"
            ;;
    esac
}

print_pkg_name()
{
    local pmtype="$(__get_pmtype "$1" "$PMTYPE")"
    case $pmtype in
        *-dpkg)
            dpkg_query_package_field "Package" "$@"
            ;;
        *-rpm)
            rpm_query_package_field "name" "$@"
            ;;
    esac
}

print_binpkgfilelist()
{
    local PKGDIR="$1"
    local PKGNAME="$(basename "$2")"
    local f
    # use real file names: the name built from NVRA misses disttag (ROSA: -alt1rosa-rosa2021.1)
    find "$PKGDIR" ! -name '*.src.rpm' -name '*.rpm' | while read -r f ; do
        if [ "$(a= rpmquery -p --qf='%{sourcerpm}' "$f" 2>/dev/null)" = "$PKGNAME" ] ; then
            printf '%s ' "$f"
        fi
    done
}



PKGNAMEMASK4="6\(.*\)[_-]\([^_-]*\)[_-]\(.*[0-9].*\):\(.*\)$"
PKGNAMEMASK3="^\(.*\)[_-]\([^_-]*\)[_-]\(.*[0-9].*\)$"

PKGNAMEMASK="\(.*\)-\([0-9].*\)-\(.*[0-9].*\)\.\(.*\)\.\(.*\)"

print_name()
{
    # FIXME:
    # don't change name (false cases)
    #echo "$@" | xargs -n1 echo | sed -e "s|$PKGNAMEMASK4|\1-\2-\3|" -e "s|$PKGNAMEMASK3|\1|"
    echo "$@" | xargs -n1 echo
}

print_shortname()
{
    #if [ "$
    #echo "$@" | xargs -n1 echo | sed -e "s|$PKGNAMEMASK4|\1-\2-\3|" -e "s|$PKGNAMEMASK3|\1|"
    print_pkgname "$@" | xargs -n1 echo | sed -e "s|$PKGNAMEMASK3|\1|"
}

print_version()
{
    echo "$1" | xargs -n1 echo | sed -e "s|$PKGNAMEMASK4|\1-\2-\3|" -e "s|$PKGNAMEMASK3|\2|"
}

print_release()
{
    echo "$1" | xargs -n1 echo | sed -e "s|$PKGNAMEMASK4|\1-\2-\3|" -e "s|$PKGNAMEMASK3|\3|"
}

print_version_release()
{
    echo "$1" | xargs -n1 echo | sed -e "s|$PKGNAMEMASK4|\1-\2-\3|" -e "s|$PKGNAMEMASK3|\2-\3|"
}

print_pkgname()
{
    local i
    for i in $@ ; do
        # TODO: deb and other, arch string
        echo "$(basename "$i") " | sed -e "s|\.[a-z_0-9]*\.rpm||g" -e "s|\(.*\)_\(.*\)_[a-z_0-9]*\.deb|\1-\2|g"
    done
}

print_srcname()
{
    print_name "$(print_srcpkgname "$@")"
}

print_specname()
{
    # CHECKME: it is possible to have two or more specs in one package?
    a= rpm -qlp "$@" | grep "\.spec\$"
}

print_srcpkgname()
{

    if [ -n "$FNFLAG" ] ; then
        rpm_query_package_field "sourcerpm" "$@"
        return
    fi

    # if PKFLAG
    case $PMTYPE in
        apt-dpkg)
            fatal "Unknown command for get source package name via dpkg"
            ;;
        urpm-rpm)
            docmd urpmq --sourcerpm "$@"
            return
            ;;
        dnf-rpm|dnf5-rpm)
            showcmd $DNFCMD repoquery --qf '%{SOURCERPM}\n' "$@"
            a= $DNFCMD repoquery --qf '%{SOURCERPM}\n' "$@"
            return
            ;;
    esac

    # FIXME: only for installed rpm packages
    rpm_query_package_field "sourcerpm" "$@"
}

compare_version()
{
    case $PMTYPE in
        *-rpm)
            # rpmevrcmp exists in ALT Linux only
            if is_command rpmevrcmp ; then
                a= rpmevrcmp "$@"
            else
                a= rpm --eval "%{lua:print(rpm.vercmp('$1', '$2'))}"
            fi
            ;;
        *-dpkg)
            a= dpkg --compare-versions "$1" lt "$2" && echo "-1" && return
            a= dpkg --compare-versions "$1" eq "$2" && echo "0" && return
            echo "1"
            ;;
        *)
            fatal "Not implemented for $PMTYPE"
            ;;
    esac
}


is_pkg_enough()
{
    local needed="$2"
    local PKG="$1"
    local ver

    is_installed $PKG || return

    ver=$(print_pkg_version "$PKG" | head -n1)
    if [ -n "$ver" ] && [ "$(compare_version "$ver" "$needed")" = "-1" ] ; then
        return 1
    fi
    return 0
}


construct_name()
{
    local name="$1"
    local version="$2"
    local arch="$3"
    local pkgtype="$4"
    local ds="$5"
    local pds="$6"

    [ -n "$arch" ] || arch="$DISTRARCH"
    [ -n "$pkgtype" ] || pkgtype="$PKGFORMAT"
    [ -n "$ds" ] || ds=$(get_pkg_name_delimiter $pkgtype)
    [ -z "$pds" ] && pds="$ds" && [ "$pds" = "-" ] && pds="."
    [ -n "$version" ] && version="$ds$version"
    echo "${name}${version}${pds}$arch.$pkgtype"
}

epm_print_help()
{
message '
  Examples:
    epm print info [args]                    print system and distro info (via distro_info command)
    epm print name [from filename|for package] NN        print only name of package name or package file
    epm print shortname [for package] NN        print only short name of package name
    epm print version [from filename|for package] NN     print only version of package name or package file
    epm print release [from filename|for package] NN     print only release of package name or package file
    epm print version-release [from filename|for package] NN     print only release-release of package name or package file
    epm print arch [from filename|for package] NN     print arch  of package name or package file
    epm print field FF for package NN        print field of the package
    epm print pkgname from filename NN       print package name for the package file
    epm print srcname from filename NN       print source name for the package file
    epm print srcpkgname from [filename|package] NN    print source package name for the binary package file
    epm print specname from filename NN      print spec filename for the source package file
    epm print binpkgfilelist in DIR for NN   list binary package(s) filename(s) from DIR for the source package file
    epm print compare [package] version N1 N2          compare (package) versions and print -1 (N1 < N2), 0 (N1 == N2), 1 (N1 > N2)
    epm print enough [package version] package version   returns true if the package with the version or above is installed
    epm print constructname <name> <version> [arch] [pkgtype] [delimiter1] [delimiter2]  print distro dependend package filename from args name version arch pkgtype
    epm print epm-config                                 print current epm configuration
'
}

epm_print()
{
    local WHAT="$1"
    shift
    local FNFLAG=
    local PKFLAG=
    [ "$1" = "from" ] && shift
    [ "$1" = "for" ] && shift
    [ "$1" = "of" ] && shift
    [ "$1" = "in" ] && shift
    if [ "$1" = "filename" ] ; then
        FNFLAG="$1"
        shift
    fi

    if [ "$1" = "package" ] ; then
        PKFLAG="$1"
        shift
    fi

    case "$WHAT" in
        "")
            fatal "Use epm print --help to get help."
            ;;
        "-h"|"--help"|"help")
            epm_print_help
            ;;
        "name")
            [ -n "$1" ] || fatal "Arg is missed"
            if [ -n "$FNFLAG" ] ; then
                print_name "$(print_pkgname "$@")"
            elif [ -n "$PKFLAG" ] ; then
                print_pkg_name "$@"
            else
                print_name "$@"
            fi
            ;;
        "arch")
            [ -n "$1" ] || fatal "Arg is missed"
            if [ -n "$FNFLAG" ] ; then
                print_pkg_arch "$@"
            elif [ -n "$PKFLAG" ] ; then
                print_pkg_arch "$@"
            else
                print_pkg_arch "$@"
            fi
            ;;
        "version")
            [ -n "$1" ] || fatal "Arg is missed"
            if [ -n "$FNFLAG" ] ; then
                print_version "$(print_pkgname "$@")"
            elif [ -n "$PKFLAG" ] ; then
                print_pkg_version "$@"
            else
                print_version "$@"
            fi
            ;;
        "release")
            [ -n "$1" ] || fatal "Arg is missed"
            if [ -n "$FNFLAG" ] ; then
                print_release "$(print_pkgname "$@")"
            elif [ -n "$PKFLAG" ] ; then
                print_pkg_release "$@"
            else
                print_release "$@"
            fi
            ;;
        "shortname")
            [ -n "$1" ] || exit 0 #fatal "Arg is missed"
            print_shortname "$@"
            ;;
        "version-release")
            [ -n "$1" ] || fatal "Arg is missed"
            if [ -n "$FNFLAG" ] ; then
                print_version_release "$(print_pkgname "$@")"
            elif [ -n "$PKFLAG" ] ; then
                print_pkg_version_release "$@"
            else
                print_version_release "$@"
            fi
            ;;
        "field")
            [ -n "$1" ] || fatal "Arg is missed"
            local FIELD="$1"
            shift
            [ "$1" = "for" ] && shift
            [ "$1" = "package" ] && shift
            query_package_field "$FIELD" "$@"
            ;;
        "pkgname")
            [ -n "$FNFLAG" ] || fatal 'print $WHAT works only for filename(s)'
            [ -n "$1" ] || fatal "Arg is missed"
            # TODO: drop_pkg_extensions
            print_pkgname "$@"
            ;;
        "srcname")
            [ -n "$FNFLAG" ] || fatal 'print $WHAT works only for filename(s)'
            [ -n "$1" ] || fatal "Arg is missed"
            print_srcname "$@"
            ;;
        "srcpkgname")
            [ -n "$FNFLAG" ] || [ -n "$PKFLAG" ] || fatal 'print $WHAT works only for filename(s)'
            [ -n "$1" ] || fatal "Arg is missed"
            print_srcpkgname "$@"
            ;;
        "specname")
            [ -n "$FNFLAG" ] || [ -n "$PKFLAG" ] || fatal 'print $WHAT works only for filename(s)'
            [ -n "$1" ] || fatal "Arg is missed"
            print_specname "$@"
            ;;
        "binpkgfilelist")
            # TODO: rpm only
            # TODO: replace get_binpkg_list
            local DIR="$1"
            shift
            [ "$1" = "for" ] && shift
            [ -n "$DIR" ] || fatal "DIR arg is missed"
            [ -n "$1" ] || fatal "source package filename is missed"
            print_binpkgfilelist "$DIR" "$1"
            ;;
        "compare")
            [ "$1" = "version" ] && shift
            [ -n "$1" ] || fatal "Arg is missed"
            #if [ -n "$PKFLAG" ] ; then
            #    query_package_field "name" "$@"
            #else
                 compare_version "$1" "$2"
            #fi
            ;;
        "enough")
            [ "$1" = "package" ] && shift
            [ "$2" = "version" ] && shift
            [ -n "$1" ] || fatal "Arg is missed"
            [ -n "$2" ] || fatal "Arg is missed"
            is_pkg_enough "$1" "$2"
            ;;
        "constructname")
            construct_name "$@"
            ;;
        "filesize")
            get_filesize "$@"
            ;;
        "info")
            export EPMVERSION
            $DISTRVENDOR "$@"
            ;;
        "epm-config")
            for i in $CONFIGDIR/eepm.conf $CONFIGDIR/conf.d/*.conf ; do
                [ -f "$i" ] || continue
                # skip files with only comments
                grep -q '^[^#]' "$i" || continue
                echo "# $i"
                grep '^[^#]' "$i"
                echo
            done
            ;;
        *)
            fatal 'Unknown command $ epm print $WHAT. Use epm print help for get help.'
            ;;
    esac
}

# File bin/epm-programs:


epm_programs()
{
    case $DISTRNAME in
        FreeBSD|NetBSD|OpenBSD|Solaris)
            local DESKTOPDIR=/usr/local/share/applications
            ;;
        *)
            local DESKTOPDIR=/usr/share/applications
            ;;
    esac

    [ -d "$DESKTOPDIR" ] || fatal "There is no $DESKTOPDIR dir on the system."

    if [ -n "$short" ] ; then
        cd $DESKTOPDIR || fatal
        showcmd ls -1 *.desktop
        ls -1 *.desktop
        exit
    fi

    #find /usr/share/applications -type f -name "*.desktop" | while read f; do pkg_files="$f" quiet=1 short=1 epm_query_file ; done | sort -u
    showcmd "find $DESKTOPDIR -type f -print0 -name "*.desktop" | xargs -0 $0 -qf --quiet --short | sort -u"
    find $DESKTOPDIR -type f -print0 -name "*.desktop" | \
        xargs -0 $0 -qf --quiet --short | sort -u
}

# File bin/epm-provides:


epm_provides_files()
{
    local pkg_files="$*"
    [ -n "$pkg_files" ] || return

    local PKGTYPE="$(get_package_type $pkg_files)"

    case $PKGTYPE in
        rpm)
            assure_exists rpm
            if [ -n "$short" ] ; then
                docmd rpm -q --provides -p $pkg_files | sed -e 's| .*||'
            else
                docmd rpm -q --provides -p $pkg_files
            fi
            ;;
        deb)
            assure_exists dpkg
            # FIXME: will we provide ourself?
            docmd dpkg -I $pkg_files | grep "^ *Provides:" | sed "s|^ *Provides:||g"
            ;;
        ELF)
            # for libraries: SONAME, for executables: file path
            local soname
            soname="$(LC_ALL=C a="" readelf -d "$pkg_files" 2>/dev/null | grep "(SONAME)" | sed -e 's|.*\[\(.*\)\]|\1|')"
            if [ -n "$soname" ] ; then
                if [ "$(get_elf_class "$pkg_files")" = "64" ] ; then
                    echo "$soname()(64bit)"
                else
                    echo "$soname"
                fi
            else
                # executable - provide file path
                readlink -f "$pkg_files"
            fi
            ;;
        *)
            fatal 'Have no suitable command for $PKGTYPE in epm_provides_files()'
            ;;
    esac
}


epm_provides_names()
{
    local pkg_names="$*"
    local CMD
    [ -n "$pkg_names" ] || return

case $PMTYPE in
    apt-rpm)
        # FIXME: need fix for a few names case
        # TODO: separate this function to two section
        if is_installed $pkg_names ; then
            CMD="rpm -q --provides"
        else
            EXTRA_SHOWDOCMD=' | grep "Provides:"'
            set_aptcache
            if [ -n "$short" ] ; then
                docmd $APTCACHE show $pkg_names | grep "Provides:" | sed -e 's|, |\n|g' -e 's|Provides: ||' -e 's| .*||'
            else
                docmd $APTCACHE show $pkg_names | grep "Provides:" | sed -e 's|, |\n|g' -e 's|Provides: ||'
            fi
            return
        fi
        ;;
    apm-rpm)
        # FIXME: need fix for a few names case
        # TODO: separate this function to two section
        if is_installed $pkg_names ; then
            CMD="rpm -q --provides"
        else
            docmd apm system info --full --format=json $pkg_names | parse_json_values "data packageInfo provides"
            return
        fi
        ;;

    urpm-rpm)
        if is_installed $pkg_names ; then
            CMD="rpm -q --provides"
        else
            CMD="urpmq --provides"
        fi
        ;;
    zypper-rpm)
        if is_installed $pkg_names ; then
            CMD="rpm -q --provides"
        else
            fixme "FIXME: use hi level commands or download firstly"
        fi
        ;;
    yum-rpm)
        if is_installed $pkg_names ; then
            CMD="rpm -q --provides"
        else
            fixme "FIXME: use hi level commands or download firstly"
        fi
        ;;
    dnf-rpm|dnf5-rpm)
        if is_installed $pkg_names ; then
            CMD="rpm -q --provides"
        else
            CMD="$DNFCMD repoquery --provides"
        fi
        ;;
    emerge)
        assure_exists equery
        CMD="equery files"
        ;;
    pkgng)
        CMD="pkg info -b"
        ;;
    apt-dpkg)
        # FIXME: need fix for a few names case
        if is_installed $pkg_names ; then
            showcmd dpkg -s $pkg_names
            a='' dpkg -s $pkg_names | grep "^Provides:" | sed "s|^Provides:||g"
            return
        else
            EXTRA_SHOWDOCMD=' | grep "Provides:"'
            set_aptcache
            docmd $APTCACHE show $pkg_names | grep "Provides:" | sed -e 's|, |\n|g' | grep -v "^Provides:"
            return
        fi
        ;;
    *)
        fatal 'Have no suitable command for $PMTYPE in epm_provides()'
        ;;
esac

if [ -n "$direct" ] && [ "$CMD" = "rpm -q --provides" ] ; then
    # do universal provides
    docmd $CMD $pkg_names | sed -e 's| .*||' | grep -F "()"
    a= $CMD $pkg_names | sed -e 's| .*||' | grep -v -E "^(lib|ld-linux)"
elif [ -n "$short" ] ; then
    docmd $CMD $pkg_names | sed -e 's| .*||'
else
    docmd $CMD $pkg_names
fi

}

epm_provides()
{
    # if possible, it will put pkg_urls into pkg_files or pkg_names
    if [ -n "$pkg_urls" ] ; then
        __handle_pkg_urls_to_checking
    fi

    [ -n "$pkg_filenames" ] || fatal "Provides: package name is missed"

    epm_provides_files $pkg_files
    # shellcheck disable=SC2046
    [ -z "$pkg_names" ] || epm_provides_names $(print_name $pkg_names)
}

# File bin/epm-query:


__print_with_arch_suffix()
{
    local pkg="$1"
    local suffix="$2"
    [ -n "$pkg" ] || return 1
    # do not change if some suffix already exists
    echo "$pkg" | grep -q "(x86-32)$" && echo "$pkg" | sed -e "s|(x86-32)$|.i686|" && return 1
    echo "$pkg" | grep "\.x86_64$" && return 1
    echo "$pkg" | grep "\.noarch$" && return 1
    echo "$pkg" | grep "\.i[56]86$" && return 1
    echo "$pkg$suffix"
}

exp_with_arch_suffix()
{
    local suffix

    [ "$DISTRARCH" = "x86_64" ] || { cat ; return ; }
    [ "$DISTRNAME" = "ROSA" ] &&  { cat ; return ; }

    # TODO: it is ok for ALT rpm to remove with this suffix
    # TODO: separate install and remove?
    case $PMTYPE in
        yum-rpm|dnf-rpm|dnf5-rpm)
            suffix=".x86_64"
            ;;
        *)
            cat
            return
            ;;
    esac

    # TODO: use estrlist or some function to do it
    local pkg
    for pkg in $(cat) ; do
        local p
        # check only packages without arch
        p="$(__print_with_arch_suffix "$pkg" .i686)" || { echo "$pkg" ; continue ; }
        # add arch suffix only if arch package already installed (otherwise we don't know package arch)
        is_installed "$p" || { echo "$pkg" ; continue ; }
        echo "$pkg.x86_64"
    done
}


_get_grep_exp()
{
    local def="^$1$"
    [ "$PMTYPE" != "emerge" ] && echo "$def" && return
    # Gentoo hack: support for short package form
    echo "$1" | grep -q "/" && echo "$def" && return
    echo "/$1$"
}

_shortquery_via_packages_list()
{
    local res=1
    local grepexp
    local firstpkg=$1
    shift

    grepexp=$(_get_grep_exp $firstpkg)

    # TODO: we miss status due grep
    # Note: double call due stderr redirect
    # Note: we use short=1 here due grep by ^name$
    # separate first line for print out command
    (short=1 epm_packages $firstpkg | grep -- "$grepexp") && res=0 || res=1

    local pkg
    for pkg in "$@" ; do
        grepexp=$(_get_grep_exp $pkg)
        (short=1 epm_packages $pkg 2>/dev/null) | grep -- "$grepexp" || res=1
    done

    # TODO: print in query (for user): 'warning: package $pkg is not installed'
    return $res
}

_query_via_packages_list()
{
    local res=1
    local grepexp
    local firstpkg=$1
    shift

    grepexp=$(_get_grep_exp $firstpkg)

    # TODO: we miss status due grep
    # TODO: grep correctly
    # Note: double call due stderr redirect
    # Note: we use short=1 here due grep by ^name$
    # separate first line for print out command
    (short=1 epm_packages $firstpkg) | grep -q -- "$grepexp" && (quiet=1 epm_packages $firstpkg) && res=0 || res=1

    local pkg
    for pkg in "$@" ; do
        grepexp=$(_get_grep_exp $pkg)
        (short=1 epm_packages $pkg 2>/dev/null) | grep -q -- "$grepexp" && (quiet=1 epm_packages $pkg) || res=1
    done

    return $res
}

__epm_get_hilevel_nameform()
{
    [ -n "$*" ] || return

    case $PMTYPE in
        apt-rpm|apm-rpm)
            # use # as delimeter for apt
            local pkg
            pkg=$(a='' rpm -q --queryformat "%{NAME}=%{SERIAL}:%{VERSION}-%{RELEASE}\n" -- $1)
            # for case if serial is missed
            echo $pkg | grep -q "(none)" && pkg=$(a='' rpm -q --queryformat "%{NAME}#%{VERSION}-%{RELEASE}\n" -- $1)
            # HACK: can use only for multiple install packages like kernel
            echo $pkg | grep -q kernel || return 1
            echo $pkg
            return
            ;;
        yum-rpm|dnf-rpm|dnf5-rpm)
            # just use strict version with Epoch and Serial
            local pkg
            #pkg=$(rpm -q --queryformat "%{EPOCH}:%{NAME}-%{VERSION}-%{RELEASE}.%{ARCH}\n" -- $1)
            #echo $pkg | grep -q "(none)" && pkg=$(rpm -q --queryformat "%{NAME}-%{VERSION}-%{RELEASE}.%{ARCH}\n" -- $1)
            pkg=$(a='' rpm -q --queryformat "%{NAME}-%{VERSION}-%{RELEASE}.%{ARCH}\n" -- $1)
            echo $pkg
            return
            ;;
        *)
            return 1
            ;;
    esac
}

__epm_get_hilevel_name()
{
    local i
    for i in $@ ; do
        local pkg
        # get short form in pkg
        # FIXME: where we use it? continue or pkg=$i?
        quiet=1 pkg=$(__epm_query_shortname "$i" 2>/dev/null) || pkg="$i" #continue # drop not installed packages
        # if already short form, skipped
        [ "$pkg" = "$i" ] && echo "$i" && continue
        # try get long form or use short form
        __epm_get_hilevel_nameform "$i" || echo $pkg
    done
}

__epm_query_file()
{
    local CMD

    [ -z "$*" ] && return

    case $PMTYPE in
        *-rpm)
            CMD="rpm -qp"
            [ -n "$short" ] && CMD="rpm -qp --queryformat %{name}\n"
            ;;
        *-dpkg)
            CMD="dpkg-deb --show --showformat=\${Package}-\${Version}\n"
            [ -n "$short" ] && CMD="dpkg-query --show --showformat=\${Package}\n"
            ;;
        *)
            fatal "Do not know command for query file package"
            ;;
    esac

    docmd $CMD -- $@
}

__epm_query_dpkg_check()
{
    local i
    for i in $@ ; do
        a='' dpkg-query -W -f='${Status}\n' -- $i 2>/dev/null | grep -qE " (installed|half-configured|unpacked|triggers-awaited|triggers-pending)$" || return
    done
    return 0
}

__epm_query_name()
{
    local CMD

    [ -z "$*" ] && return

    case $PMTYPE in
        *-rpm)
            CMD="rpm -q"
            ;;
        *-dpkg)
            #docmd dpkg -l $@ | grep "^ii"
            #CMD="dpkg-query -W --showformat=\${Package}-\${Version}\n"
            __epm_query_dpkg_check $@ || return
            docmd dpkg-query -W "--showformat=\${Package}-\${Version}\n" -- $@
            return
            ;;
        npackd)
            docmd npackdcl path --package=$1
            return
            ;;
        conary)
            CMD="conary query"
            ;;
        eopkg)
            showcmd eopkg blame $1
            local str
            str="$(LC_ALL=C a='' eopkg blame $1 | grep "^Name")"
            [ -n "$str" ] || return 1
            echo "$str" | sed -e "s|Name[[:space:]]*: \(.*\), version: \(.*\), release: \(.*\)|\1-\2-\3|"
            return
            ;;
        pisi)
            showcmd pisi blame $1
            local str
            str="$(LC_ALL=C a='' pisi blame $1 | grep "^Name")"
            [ -n "$str" ] || return 1
            echo "$str" | sed -e "s|Name[[:space:]]*: \(.*\), version: \(.*\), release: \(.*\)|\1-\2-\3|"
            return
            ;;
        #homebrew)
        #    showcmd "brew info $1"
        #    local HBRESULT
        #    HBRESULT="$(brew info "$1" 2>/dev/null)" || return
        #    echo "$HBRESULT" | grep -q "Not installed" && return 1
        #    echo "$1"
        #    return 0
        #    ;;
        pacman)
            docmd pacman -Q $@
            return
            ;;
        # TODO: need to print name if exists
        #pkgng)
        #    CMD="pkg info -e"
        #    ;;
        # Note: slackpkg info pkgname
        *)
            # default slow workaround
            _query_via_packages_list $@
            return
            ;;
    esac

    docmd $CMD $@
}

__epm_query_shortname()
{
    local CMD

    [ -z "$*" ] && return

    case $PMTYPE in
        *-rpm)
            showcmd rpm -q --queryformat '%{name}\n' -- $@
            a='' rpm -q --queryformat '%{name}\n' -- $@
            return
            ;;
        *-dpkg)
            #CMD="dpkg-query -W --showformat=\${Package}\n"
            __epm_query_dpkg_check $@ || return
            docmd dpkg-query -W "--showformat=\${Package}\n" -- $@
            return
            ;;
        npackd)
            docmd npackdcl path --package=$1
            return
            ;;
        conary)
            CMD="conary query"
            ;;
        eopkg)
            showcmd eopkg blame $1
            local str
            str="$(LC_ALL=C a='' eopkg blame $1 | grep "^Name")"
            [ -n "$str" ] || return 1
            echo "$str" | sed -e "s|Name[[:space:]]*: \(.*\), version: \(.*\), release: \(.*\)|\1|"
            return
            ;;
        pisi)
            showcmd pisi blame $1
            local str
            str="$(LC_ALL=C a='' pisi blame $1 | grep "^Name")"
            [ -n "$str" ] || return 1
            echo "$str" | sed -e "s|Name[[:space:]]*: \(.*\), version: \(.*\), release: \(.*\)|\1|"
            return
            ;;
        homebrew)
            docmd brew info "$1" >/dev/null 2>/dev/null && echo "$1" && return
            return 1
            ;;
        # TODO: check status
        #pacman)
        #    docmd pacman -Q $@ | sed -e "s| .*||g"
        #    return
        #    ;;

        # TODO: need to print name if exists
        #pkgng)
        #    CMD="pkg info -e"
        #    ;;
        # Note: slackpkg info pkgname
        *)
            # default slow workaround
            _shortquery_via_packages_list $@
            return
            ;;
    esac

    docmd $CMD $@
}



is_installed_real()
{
    (quiet=1 __epm_query_name "$@") >/dev/null 2>/dev/null
}

is_installed()
{
    is_installed_real "$@"
}

is_installed_virtual()
{
    is_installed_real "$@" && return 1
    (quiet=1 __epm_whatprovides_installed "$@") >/dev/null 2>/dev/null
}


__get_installed_packages()
{
    case "$1" in
        /*)
            (quiet=1 get_file_owner_packages "$1") 2>/dev/null
            return
            ;;
    esac
    if is_installed_real "$1" ; then
        (quiet=1 __epm_query_shortname "$1") 2>/dev/null | uniq
        return
    fi
    (quiet=1 short=1 __epm_whatprovides_installed "$1") 2>/dev/null | sort -u
}

resolve_virtual_packages()
{
    local i providers
    for i in "$@" ; do
        if is_installed_real "$i" ; then
            echo "$i"
            continue
        fi
        providers="$(__get_installed_packages "$i")"
        if [ -n "$providers" ] && [ "$(echo "$providers" | wc -l)" = "1" ] ; then
            info 'Resolved virtual package $i to $providers'
            echo "$providers"
        else
            echo "$i"
        fi
    done
}

resolve_installed_packages()
{
    local i pkgs providers res=0
    for i in "$@" ; do
        pkgs="$(__get_installed_packages "$i")"
        if [ -z "$pkgs" ] ; then
            case "$i" in
                /*) warning 'File $i does not belong to any installed package' ;;
                *) warning 'Package $i is not installed' ;;
            esac
            res=1
            continue
        fi
        if [ "$(echo "$pkgs" | wc -l)" -gt 1 ] ; then
            providers="$(echo "$pkgs" | xargs)"
            confirm_info '$i is provided by several installed packages: $providers. All of them will be used.' || return
        fi
        echo "$pkgs"
    done
    return $res
}

filter_pkgnames_to_short()
{
    local names="$(cat)"
    __epm_query_shortname $names
}

epm_query()
{
    [ -n "$pkg_filenames" ] || fatal "Query: package name is missed"

    __epm_query_file $pkg_files || return

    if [ -n "$short" ] ; then
        # shellcheck disable=SC2046
        __epm_query_shortname $(print_name $pkg_names) && return
    else
        # shellcheck disable=SC2046
        __epm_query_name $(print_name $pkg_names) && return
    fi

    # fallback: try to find installed package by provides
    local i
    for i in $(print_name $pkg_names) ; do
        local result
        result="$(quiet=1 __epm_whatprovides_installed "$i" 2>/dev/null)" || continue
        [ -n "$result" ] || continue
        info 'Installed package providing $i:'
        echo "$result"
        return 0
    done

    return 1
}

# File bin/epm-query_file:


__abs_filename()
{
    if echo "$1" | grep -q "/" ; then
        echo "$1"
        return
    fi
    if [ -e "$1" ] ; then
        echo "$(pwd)/$1"
        return
    fi
    echo "$1"
}

__usrmerge_path()
{
    echo "$(realpath "$(dirname "$1")")/$(basename "$1")"
}

__do_query_file_owner()
{
    if [ -n "$short" ] ; then
        __do_short_query "$1"
    else
        __do_query "$1"
    fi
}

__do_query_real_file()
{
    local TOFILE
    local file="$1"

    # get canonical path (-L for broken symlinks where -e fails)
    if [ -e "$file" ] || [ -L "$file" ] ; then
        TOFILE="$(__abs_filename "$file")"
    else
        TOFILE="$(print_command_path "$file" || echo "$file")"
        if [ "$TOFILE" = "$file" ] ; then
            fatal 'File $TOFILE is missing in $PATH'
        else
            TOFILE="$(__usrmerge_path "$TOFILE")"
            info ' > $file is placed as $TOFILE'
        fi
    fi

    [ -n "$TOFILE" ] || return

    local RES
    __do_query_file_owner "$TOFILE"
    RES=$?

    # dpkg knows only /usr/bin/bash, not /bin/bash
    if [ "$RES" != "0" ] ; then
        local t="$(__usrmerge_path "$TOFILE")"
        if [ "$t" != "$TOFILE" ] ; then
            info ' > $TOFILE is placed as $t'
            TOFILE="$t"
            __do_query_file_owner "$TOFILE"
            RES=$?
        fi
    fi

    # get value of symbolic link
    if [ -L "$TOFILE" ] ; then
        local LINKTO
        LINKTO=$(readlink -- "$TOFILE")
        info " > $TOFILE is link to $LINKTO"
        LINKTO=$(readlink -f -- "$TOFILE")
        if [ -e "$LINKTO" ] ; then
            __do_query_real_file "$LINKTO"
            return
        fi
        return $RES
    else
        return $RES
    fi
}

dpkg_print_name_version()
{
    local ver i
    for i in "$@" ; do
        [ -n "$i" ] || continue
        ver=$(a='' dpkg -s "$i" 2>/dev/null | grep "Version:" | sed -e "s|Version: ||g")
        if [ -z "$ver" ] ; then
            echo "$i"
        else
            echo "$i-$ver"
        fi
    done
}


__dpkg_file_owners()
{
    local out
    out="$(a='' dpkg -S "$1")" || return
    echo "$out" | grep -v "^diversion by" | sed -e "s|: /.*||" | tr ',' '\n' | sed -e "s|^ *||" -e "s|:.*||"
}

__do_query()
{
    local CMD
    case $PMTYPE in
        *-dpkg)
            showcmd dpkg -S "$1"
            local owners
            owners="$(__dpkg_file_owners "$1")" || return
            dpkg_print_name_version $owners
            return ;;
        *-rpm)
            CMD="rpm -qf"
            ;;
        emerge)
            assure_exists equery
            CMD="equery belongs"
            ;;
        pacman)
            CMD="pacman -Qo"
            ;;
        pkgng)
            CMD="pkg which"
            ;;
        conary)
            CMD="conary query --path"
            ;;
        slackpkg)
            # note: need remove leading slash for grep
            docmd grep -R -- "$(echo $@ | sed -e 's|^/\+||g')" /var/log/packages | sed -e "s|/var/log/packages/||g"
            return
            ;;
        opkg)
            CMD="opkg search"
            ;;
        eopkg)
            CMD="eopkg search-file"
            ;;
        pisi)
            CMD="pisi search-file"
            ;;
        xbps)
            # FIXME: maybe it is search file?
            CMD="xbps-query -o"
            ;;
        aptcyg)
            #CMD="apt-cyg packageof"
            # is not implemented locally
            return 1
            ;;
        *)
            fatal 'Have no suitable query command for $PMTYPE'
            ;;
    esac

    docmd $CMD $@
}


__do_short_query()
{
    local CMD
    case $PMTYPE in
        *-rpm)
            CMD="rpm -qf --queryformat %{NAME}\n"
            ;;
        *-dpkg)
            showcmd dpkg -S "$1"
            __dpkg_file_owners "$1"
            return ;;
        NOemerge)
            assure_exists equery
            CMD="equery belongs"
            ;;
        NOpacman)
            CMD="pacman -Qo"
            ;;
        NOslackpkg)
            # note: need remove leading slash for grep
            docmd grep -R "$(echo $@ | sed -e 's|^/\+||g')" /var/log/packages | sed -e "s|/var/log/packages/||g"
            return
            ;;
        *)
            fatal 'Have no suitable query command for $PMTYPE'
            ;;
    esac

    docmd $CMD $@
}


get_file_owner_packages()
{
    local file="$1" owners t
    owners="$(short=1 __do_short_query "$file" 2>/dev/null)"
    if [ -z "$owners" ] ; then
        t="$(__usrmerge_path "$file")"
        [ "$t" = "$file" ] || owners="$(short=1 __do_short_query "$t" 2>/dev/null)"
    fi
    if [ -z "$owners" ] && [ -L "$file" ] ; then
        t="$(readlink -f -- "$file")"
        [ -e "$t" ] && owners="$(short=1 __do_short_query "$t" 2>/dev/null)"
    fi
    [ -n "$owners" ] || return
    echo "$owners" | sort -u
}

epm_query_file()
{
    # file can exists or not
    [ -n "$*" ] || fatal "Run query without file names"


    #load_helper epm-search_file

    res=0
    for pkg in "$@" ; do
        __do_query_real_file "$pkg" || res=$?
    done

    [ "$res" = "0" ] || info "Try epm sf for search file in all packages of the repositories"
    #|| pkg_filenames="$FULLFILEPATH" epm_search_file
    return $res
}

# File bin/epm-query_package:


__epm_query_package()
{
    (pkg_filenames="$*" quoted_args="$*" quiet=1 epm_query_package)
}

epm_query_package()
{
    [ -n "$quoted_args" ] || fatal "Please, use search with some argument or run epmqa for get all packages."
    # FIXME: do it better
    local MGS
    MGS=$(eval __epm_search_make_grep $quoted_args)
    EXTRA_SHOWDOCMD=$MGS
    # Note: get all packages list and do grep
    eval "epm_packages $MGS"
}

# File bin/epm-reinstall:


epm_reinstall_names()
{
    [ -n "$1" ] || return

    # check backend:package syntax (snap:pkg, nix:pkg)
    if __has_backend_syntax "$@" ; then
        __process_backend_arguments epm_reinstall_names "$@"
        return
    fi

    # check repo/package syntax (p10/pkg, sisyphus/pkg)
    if __has_repo_syntax "$@" ; then
        __process_repo_arguments epm_reinstall_names "$@"
        return
    fi

    case $PMTYPE in
        apt-rpm|apt-dpkg)
            local APTOPTIONS="$(subst_option non_interactive -y)"
            sudocmd apt-get $__EPM_APT_REPO_OPTIONS --reinstall $APTOPTIONS install $@
            return ;;
        aptitude-dpkg)
            sudocmd aptitude reinstall $@
            return ;;
        packagekit)
            warning "Please send me the correct command form for it"
            docmd pkcon install --allow-reinstall $@
            return ;;
        yum-rpm)
            local YUMOPTIONS="$(subst_option non_interactive -y)"
            sudocmd yum reinstall $YUMOPTIONS $@
            return ;;
        dnf-rpm|dnf5-rpm)
            local YUMOPTIONS="$(subst_option non_interactive -y)"
            sudocmd $DNFCMD $__EPM_DNF_REPO_OPTIONS reinstall $YUMOPTIONS $@
            return ;;
        homebrew)
            sudocmd brew reinstall $@
            return ;;
        pkgng)
            sudocmd pkg install -f $@
            return ;;
        termux-pkg)
            sudocmd pkg reinstall $@
            return ;;
        opkg)
            sudocmd opkg --force-reinstall install $@
            return ;;
        eopkg)
            sudocmd eopkg --reinstall install $@
            return ;;
        pisi)
            sudocmd pisi --reinstall install $@
            return ;;
        slackpkg)
            sudocmd_foreach "/usr/sbin/slackpkg reinstall" $@
            return ;;
    esac

    # fallback to generic install
    epm_install_names $@
}

epm_reinstall_files()
{
    [ -z "$1" ] && return

    case $PMTYPE in
        apt-rpm)
            sudocmd rpm -Uvh --force $@ && return
            sudocmd apt-get --reinstall install $@
            return ;;
        apt-dpkg|aptitude-dpkg)
            sudocmd dpkg -i $@
            return ;;
        slackpkg)
            sudocmd_foreach "/sbin/installpkg" $@
            return ;;
    esac

    # other systems can install file package via ordinary command
    epm_reinstall_names $@
}


epm_reinstall()
{
    [ -n "$pkg_filenames" ] || fatal "Reinstall: package name is missed."

    warmup_lowbase

    # get package name for hi level package management command (with version if supported and if possible)
    pkg_names=$(__epm_get_hilevel_name $pkg_names)

    warmup_hibase

    epm_reinstall_names $pkg_names || return
    epm_reinstall_files $pkg_files
}


# File bin/epm-release_downgrade:


get_prev_release()
{
    local FROM="$1"
    case "$FROM" in
    "p8")
        echo "p7" ;;
    "p9")
        echo "p8" ;;
    "p10")
        echo "p9" ;;
    "p11")
        echo "p10" ;;
    "c7")
        echo "c6" ;;
    "c8")
        echo "c7" ;;
    "c8.1")
        echo "c8" ;;
    "c8.2")
        echo "c8.1" ;;
    "c9f1")
        echo "c8" ;;
    "c9f2")
        echo "c9f1" ;;
    "c10f2")
        echo "c10f1" ;;
    "10")
        echo "9" ;;
    *)
        echo "$FROM" ;;
    esac
}

epm_release_downgrade()
{
    assure_root
    assure_safe_run
    info "Starting upgrade/switch whole system to other release"
    info "Check also http://wiki.etersoft.ru/Admin/UpdateLinux"

    cd /tmp || fatal
    # TODO: it is possible eatmydata does not do his work
    export EPMNOEATMYDATA=1

    case $BASEDISTRNAME in
    "alt")
        [ "$PMTYPE" = "apt-rpm" ] || fatal 'Release switching on ALT is supported only with apt-rpm (not $PMTYPE) yet'
        DISTRVERSION="$(__normalize_alt_release "$DISTRVERSION")"

        # try to detect current release by repo
        if [ "$DISTRVERSION" = "Sisyphus" ] || [ "$DISTRVERSION" = "Deferred" ] || [ -z "$DISTRVERSION" ] ; then
            local dv
            dv="$(__detect_alt_release_by_repo)"
            if [ -n "$dv" ] && [ "$dv" != "$DISTRVERSION" ] ; then
                DISTRVERSION="$dv"
                info 'Detected running $DISTRNAME $DISTRVERSION (according to using repos)'
            fi
        fi

        TARGET=""
        [ -n "$3" ] && fatal "Too many args: $*"
        if [ -n "$2" ] ; then
            DISTRVERSION="$(__normalize_alt_release "$1")"
            info "Force current distro version as $DISTRVERSION"
            TARGET="$2"
        elif [ -n "$1" ] ; then
            TARGET="$1"
        fi

        TARGET="$(__normalize_alt_release "$TARGET")"
        [ -n "$TARGET" ] || TARGET="$(get_prev_release "$DISTRVERSION")"

        __switch_alt_to_distro "$DISTRVERSION" "$TARGET" || return
        info 'Done. The system has been successfully downgraded to the previous release $TARGET.'

        return 0
        ;;
    *)
        ;;
    esac

    case $PMTYPE in
    apt-rpm)
        #docmd epm update
        info 'Have no idea how to downgrade $DISTRNAME'
        ;;
    *-dpkg)
        assure_exists do-release-upgrade update-manager-core
        sudocmd do-release-upgrade
        ;;
    packagekit)
        docmd pkcon upgrade-system "$@"
        ;;
    yum-rpm)
        docmd epm install rpm yum
        sudocmd yum clean all
        info "Try manually:"
        showcmd rpm -Uvh http://mirror.yandex.ru/fedora/linux/releases/16/Fedora/x86_64/os/Packages/fedora-release-16-1.noarch.rpm
        showcmd epm Upgrade
        ;;
    dnf-rpm|dnf5-rpm)
        info "Check https://fedoraproject.org/wiki/DNF_system_upgrade for an additional info"
        docmd epm install dnf
        #docmd epm install epel-release yum-utils
        sudocmd $DNFCMD --refresh upgrade
        #sudocmd $DNFCMD clean all
        assure_exists dnf-plugin-system-upgrade
        sudocmd $DNFCMD upgrade --refresh
        local RELEASEVER="$1"
        [ -n "$RELEASEVER" ] || RELEASEVER=$(($DISTRVERSION + 1))
        #[ -n "$RELEASEVER" ] || fatal "Run me with new version"
        confirm_info 'Upgrade to $DISTRNAME/$RELEASEVER'
        sudocmd $DNFCMD system-upgrade download --refresh --releasever=$RELEASEVER
        # TODO: from docs:
        # dnf system-upgrade reboot
        # FIXME: download all packages again
        sudocmd $DNFCMD distro-sync --releasever=$RELEASEVER
        info "Run epm autoorphans to remove orphaned packages"
        ;;
    urpm-rpm)
        sudocmd urpmi.removemedia -av
        info "Try do manually:"
        showcmd urpmi.addmedia --distrib http://mirror.yandex.ru/mandriva/devel/2010.2/i586/
        sudocmd urpmi --auto-update --replacefiles
        ;;
    zypper-rpm)
        docmd epm repolist
        # TODO
        # sudocmd zypper rr <номер_репозитория>
        showcmd rr N
        showcmd epm ar http://mirror.yandex.ru/opensuse/distribution/11.1/repo/oss 11.1oss
        showcmd zypper ref
        docmd epm update
        docmd epm install rpm zypper
        docmd epm upgrade
        ;;
    pacman)
        epm Upgrade
        ;;
    conary)
        epm Upgrade
        ;;
    emerge)
        epm Upgrade
        ;;
    guix)
        sudocmd guix pull --verbose
        ;;
    *)
        fatal 'Have no suitable command for $PMTYPE in epm_release_downgrade()'
        ;;
    esac

}

# File bin/epm-release_upgrade:


assure_safe_run()
{
    if [ "$TERM" = "linux" ] ; then
        message "You have the best choise to run the '# epm release-upgrade' from text console."
        return
    fi
    if [ "$TERM" != "screen" ] ; then
        if [ -n "$force" ] ; then
            message 'You force me running not under screen (TERM=$TERM now)! You can lost your system!'
            return
        else
            warning 'It is very dangerous to upgrade to next release from a GUI (your TERM=$TERM).'
            if is_installed screen ; then
                warning "You have 'screen' already installed, just run upgrade via screen (check https://losst.ru/komanda-screen-linux if needed)."
            else
                warning "It is recommended install 'screen' and run upgrade via screen (check https://losst.ru/komanda-screen-linux if needed)."
            fi
            fatal "or run me with --force if you understand the risk."
        fi
    fi

    # run under screen, check if systemd will not kill our processes
    local res
    if ! is_active_systemd ; then
        return
    fi

    res="$(a= busctl get-property org.freedesktop.login1 /org/freedesktop/login1 org.freedesktop.login1.Manager KillUserProcesses)"
    if [ "$res" = "b false" ] ; then
        message "Good news: systemd-logind will not kill your screen processes (KillUserProcesses=false)"
        return
    else
        if [ -n "$force" ] ; then
            warning "You force runnning even if systemd-logind kills screen on disconnect"
        else
            if ! epm installed systemd-settings-disable-kill-user-processes ; then
                docmd epm install systemd-settings-disable-kill-user-processes || fatal "Can't install the package above. Fix it or run with --force."
            fi
            # commented, will kick off the user from the system (ALT issue 50580)
            #docmd serv systemd-logind restart || fatal "Can't restart systemd-logind service. Fix it or run with --force."
            fatal "Now you need relogin to the system. In this session your screen still will be killed."
        fi
    fi

    # check too: KillExcludeUsers

    # can continue
    return 0
}

__wcount()
{
    echo "$*" | wc -w
}

__p11_upgrade_fix()
{
    # Only stable branches need apt-conf-branch. Deferred and Sisyphus use
    # apt-conf-sisyphus, which must not be replaced with the conflicting package.
    if [ "$TO" != "Deferred" ] && [ "$TO" != "Sisyphus" ] ; then
        if ! docmd epm installed apt-conf-branch ; then
            info "Need to install default apt-conf-branch package to avoid missing $TO repo"
            docmd epm install apt-conf-branch || fatal
        fi
    fi
    # файл /etc/openssl/openssl.cnf из устанавливаемого пакета openssl-config-3.2.0-alt1.noarch конфликтует с файлом из пакета libcrypto10-1.0.2u-alt1.p9.2.x86_64
    docmd epm remove libcrypto10 libssl10

    # libcrypto1.1 workaround
    #docmd epm install sisyphus 2024/05/22/libcrypto1.1
}

__sisyphus_downgrade_fix()
{
    if [[ ! $(docmd epm installed apt-conf-branch) ]]; then 
        info "Need to install default apt-conf package to avoid missing $TO repo"
        docmd epm install apt-conf-branch || fatal
    fi
}

__detect_alt_release_by_repo()
{
    local BRD
    BRD="$(epm --quiet repo list | sed -n -E '
        /^[[:space:]]*#/d
        /Etersoft\/Sisyphus\/Deferred(_BETA|_DEVEL)?\// { s/.*//; s/^/Deferred/; p; d; }
        /[/ ]Sisyphus\// { s/.*//; s/^/Sisyphus/; p; d; }
        s!.*[/ ]([tpc][0-9]+([f.][0-9]+)?)/branch/.*!\1!p
    ' | sort -u)"
    if [ "$(__wcount $BRD)" = "1" ] ; then
        echo "$BRD"
        return
    fi

    return 1
}


__get_conflict_release_pkg()
{
    # check both files as branding packages may own either
    epm qf --quiet --short /etc/fedora-release /etc/altlinux-release 2>/dev/null | head -n1
}

get_fix_release_pkg()
{
    local TOINSTALL=''

    local FORCE=''
    if [ "$1" = "--force" ] ; then
        FORCE="$1"
        shift
    fi

    local TO="$1"

    if [ "$TO" = "Sisyphus" ] || [ "$TO" = "Deferred" ] ; then
        # Deferred uses the Sisyphus configuration and release packages.
        echo "apt-conf-sisyphus"
        # apt-conf-sisyphus conflicts with apt-conf-branch and apt-conf-deferred
        epm installed apt-conf-branch && echo "apt-conf-branch-"
        epm installed apt-conf-deferred && echo "apt-conf-deferred-"
        #for i in apt apt-rsync libapt libpackagekit-glib librpm7 packagekit rpm synaptic realmd libldap2 ; do
        #    epm installed $i && echo "$i"
        #done

    else
        epm installed apt-conf-branch && echo "apt-conf-branch" && epm installed apt-conf-sisyphus && echo "apt-conf-sisyphus-"
    fi

    # package names are lowercase (altlinux-release-sisyphus, not altlinux-release-Sisyphus)
    local to_lower="$(echo "$TO" | tr '[:upper:]' '[:lower:]')"

    if [ "$FORCE" = "--force" ] ; then
        # assure we have set needed release
        TOINSTALL="altlinux-release-$to_lower"
    else
        # just assure we have /etc/altlinux-release and switched from sisyphus
        if [ ! -s /etc/altlinux-release ] || epm qf /etc/altlinux-release | grep -q sisyphus ; then
            TOINSTALL="altlinux-release-$to_lower"
        fi
    fi

    #local AR="$(epm --short qf /etc/altlinux-release)"
    #if [ -n "$AR" ] && [ "$AR" != "$TOINSTALL" ] ; then
    #    echo "$AR-"
    #fi

    # workaround against obsoleted altlinux-release-sisyphus package from 2008 year
    # branding-alt-sisyphus-release requires alt-os-release
    if [ "$TOINSTALL" = "altlinux-release-sisyphus" ] || [ "$TOINSTALL" = "altlinux-release-deferred" ] ; then
        TOINSTALL="branding-alt-sisyphus-release"
        echo "alt-os-release"
    fi

    if epm installed etersoft-gpgkeys ; then
        # TODO: we don't support LINUX@Etersoft for now
        # leave etersoft-gpgkeys only if we have LINUX@Etersoft repo
        #epm repo list | grep -q "LINUX@Etersoft" && echo "etersoft-gpgkeys" || echo "alt-gpgkeys"
        epm --quiet repo disable "LINUX@Etersoft"
        echo "alt-gpgkeys"
    else
        # update if installed (just print package name here to include in the install list)
        epm query --short alt-gpgkeys 2>/dev/null
    fi

    if [ -n "$TOINSTALL" ] ; then
        echo "$TOINSTALL"

        # workaround against
        #    file /etc/fedora-release from install of altlinux-release-p8-20160414-alt1 conflicts with file from package branding-simply-linux-release-8.2.0-alt1
        # problem
        local AR="$(__get_conflict_release_pkg)"
        if [ -n "$AR" ] && [ "$TOINSTALL" != "$AR" ] ; then
            #echo $AR-
            # remove conflicts package right here to workaround against asking 'Yes, do as I say!' later
            epm remove --nodeps $AR >/dev/null
        fi
    fi
}

__check_system()
{
    local TO="$1"
    shift

    # sure we have systemd if systemd is running
    if is_active_systemd ; then
        docmd epm --skip-installed install systemd || fatal
    fi

    if [ "$TO" != "Sisyphus" ] && [ "$TO" != "Deferred" ] ; then
        # skip if /etc/altlinux-release is owned by a branding package
        local release_pkg="$(__get_conflict_release_pkg)"
        if [ -n "$release_pkg" ] && rhas "$release_pkg" "^branding-" ; then
            info 'Skipping altlinux-release-$TO install: /etc/altlinux-release is owned by $release_pkg'
        elif [ "$($DISTRVENDOR --base-version)" != "$TO" ] || epm installed altlinux-release-sisyphus >/dev/null ; then
            # note: we get --base-version directly to get new version
            warning 'Current distro still is not $TO, or altlinux-release-sisyphus package is installed.'
            warning 'Trying to fix with altlinux-release-$TO'
            docmd epm install altlinux-release-$TO
            docmd epm install altlinux-os-release
        fi
    fi

    # switch from prefdm: https://bugzilla.altlinux.org/show_bug.cgi?id=26405#c47
    if is_active_systemd ; then
        if serv display-manager exists || serv prefdm exists ; then
            # don't stop running X server!
            # docmd serv dm off
            docmd serv disable prefdm
            docmd serv disable display-manager
            docmd serv enable display-manager

            # enable first available DM
            for i in lightdm sddm lxde-lxdm gdm ; do
                serv $i exists && docmd serv enable $i && break
            done
        fi
    fi

}

__epm_ru_update()
{
    docmd epm update && return
    # update failed after the branch switch: the target branch may be signed with a
    # different vendor key than the source branch sign pins (e.g. [p11] sign vs the
    # Sisyphus key), or alt-gpgkeys is obsolete. Drop the vendor signs and retry
    # (covers both "Unknown vendor ID" and signature-mismatch errors).
    info "Drop vendor signs and retry update"
    __alt_replace_sign_name ""
    docmd epm update
}

__switch_repo_to()
{
    epm_reposwitch "$@"
    __epm_ru_update || fatal
}

get_next_release()
{
    local FROM="$1"
    case "$FROM" in
    "p6")
        echo "p7" ;;
    "p7")
        echo "p8" ;;
    "p8")
        echo "p9" ;;
    "p9")
        echo "p10" ;;
    "p10")
        echo "p11" ;;
    "c6")
        echo "c7" ;;
    "c7")
        echo "c8" ;;
    "c8.1")
        echo "c8.2" ;;
    "c8")
        echo "c9f2" ;;
    "c9f1")
        echo "c9f2" ;;
    "c10f1")
        echo "c10f2" ;;
    "c10f2")
        echo "c10f3" ;;
    *)
        echo "$FROM" ;;
    esac
}

__warn_about_big_fs_block()
{
    local bsize fstype
    bsize="$(stat -f -c %s / 2>/dev/null)" || return
    [ "$bsize" -gt 65536 ] 2>/dev/null || return
    fstype="$(stat -f -c %T / 2>/dev/null)"
    warning 'The block size of / filesystem ($fstype) is $bsize bytes: rpm overestimates required disk space (error "needs NNNMB on the / filesystem").'
    info 'Free more space on / or run the upgrade with skipped disk space check:'
    info '    # apt-get dist-upgrade -o RPM::Install-Options::=--ignoresize'
}

__do_upgrade()
{
    docmd epm $non_interactive $force_yes upgrade && return
    docmd epm $non_interactive $force_yes fix
    docmd epm $non_interactive $force_yes upgrade && return
    __warn_about_big_fs_block
    # repos are switched already, release-upgrade continues from this point
    fatal 'Check the errors and run "# epm release-upgrade $TO" after fix.'
}

__normalize_alt_release()
{
    case "$1" in
        sisyphus) echo Sisyphus ;;
        deferred) echo Deferred ;;
        *) printf '%s\n' "$1" ;;
    esac
}

__alt_release_routes()
{
    EPM_RELEASE_FROM="$1" awk '
        $1 == ENVIRON["EPM_RELEASE_FROM"] {
            for (i = 3; i <= NF; i++)
                print $2, $i
        }
    ' <<'EOF'
p6        upgrade_p7               - p7
t6        upgrade_p7               p7
c6        upgrade_p7               c7
p7        upgrade_p8               - p8
t7        upgrade_p8               p8
c7        upgrade_p8               c8
c8        upgrade_c8               - c8.1 c8.2
c8.1      upgrade_c8               - c8.2
c8.2      upgrade_c8               -
p8        switch_p8_to_c8          c8 c8.1 c8.2
p8        upgrade_p9               - p9
t8        upgrade_p9               p9
c8        upgrade_p9               c9 p9
c8.1      upgrade_p9               p9
c8.2      upgrade_p9               p9
p9        upgrade_p9               p9 c9f2
p9        upgrade_p10              - p10
p10       upgrade_p10              p10
p10       upgrade_p11              p11
c10f1     upgrade_c10              c10f2
c10f2     upgrade_c10              c10f3
p9        downgrade_p8             p8
c8.1      downgrade_p8             c8 p8
p8        downgrade_p8             p8
p9        downgrade_to_c8          c8 c8.1 c8.2
p10       downgrade_p9             p9
p11       downgrade_p9             p9
Sisyphus  downgrade_rolling        p8 p9 p10 p11 c8 c8.1 c9f2 c10f1 c10f2 c10f3
Deferred  downgrade_rolling        p8 p9 p10 p11 c8 c8.1 c9f2 c10f1 c10f2 c10f3
p11       upgrade_p11_to_deferred  Deferred
p8        switch_rolling           Sisyphus Deferred
p9        switch_rolling           Sisyphus Deferred
p10       switch_rolling           Sisyphus Deferred
p11       switch_rolling           Sisyphus
Sisyphus  switch_rolling           Sisyphus Deferred
Deferred  switch_rolling           Deferred Sisyphus
EOF
}

__alt_release_suggestions()
{
    EPM_RELEASE_QUERY="$1" awk '
        function distance(query, target,    row, i, j, diagonal, above, cost) {
            for (j = 0; j <= length(target); j++)
                row[j] = j
            for (i = 1; i <= length(query); i++) {
                diagonal = row[0]
                row[0] = i
                for (j = 1; j <= length(target); j++) {
                    above = row[j]
                    cost = diagonal + (substr(query, i, 1) != substr(target, j, 1))
                    if (cost > above + 1)
                        cost = above + 1
                    if (cost > row[j - 1] + 1)
                        cost = row[j - 1] + 1
                    row[j] = cost
                    diagonal = above
                }
            }
            return row[length(target)]
        }
        BEGIN { query = tolower(ENVIRON["EPM_RELEASE_QUERY"]) }
        NF == 2 && $2 != "-" && length(query) {
            target = tolower($2)
            score = distance(query, target)
            if (index(target, query) == 1 || score <= 1 + (length(query) >= 5))
                print score, $2
        }
    ' | LC_ALL=C sort -k1,1n -k2,2 -u | head -n 3 | cut -d ' ' -f 2 | paste -sd ' ' -
}

__switch_alt_to_distro()
{
    local TO="$2"
    local FROM="$1"
    local routes route
    routes="$(__alt_release_routes "$FROM")"
    route="$(printf '%s\n' "$routes" | EPM_RELEASE_TARGET="${TO:--}" awk '
        $2 == ENVIRON["EPM_RELEASE_TARGET"] { print $1; exit }
    ')"
    if [ -z "$route" ] || [ "$TO" = "-" ] ; then
        if [ "$FROM" = "$TO" ] ; then
            info 'It seems your system is already $DISTRNAME $TO'
        else
            warning 'Have no idea how to switch from $DISTRNAME $FROM to $DISTRNAME $TO.'
            local similar
            similar="$(printf '%s\n' "$routes" | __alt_release_suggestions "$TO")"
            [ -z "$similar" ] || warning 'Did you mean one of these targets? $similar'
        fi
        return 1
    fi

    if [ "$FULLDISTRNAME" = "Etersoft Ximper" ] && [ "$TO" = "Deferred" ] ; then
        route=downgrade_ximper
    fi

    __epm_ru_update || fatal
    __alt_repofix
    info

    local repo_already_switched=""
    if [ "$(__detect_alt_release_by_repo)" = "$TO" ] ; then
        repo_already_switched=1
        info 'Repositories already point to $TO; skipping preparation from $FROM.'
    fi

    try_change_alt_repo

    case "$route" in
        upgrade_p7)
            confirm_info 'Upgrade $DISTRNAME from $FROM to $TO ...'
            if [ -z "$repo_already_switched" ] ; then
                docmd epm install --allow-remove rpm apt $(get_fix_release_pkg "$FROM") || fatal
            fi
            __switch_repo_to $TO
            docmd epm install --allow-remove rpm apt $(get_fix_release_pkg --force "$TO") || fatal "Check the errors and run '# epm release-upgrade' again"
            end_change_alt_repo
            __do_upgrade
            docmd epm update-kernel
            info "Run epm release-upgrade again for update to p8"
            ;;
        upgrade_p8)
            confirm_info 'Upgrade $DISTRNAME from $FROM to $TO ...'
            if [ -z "$repo_already_switched" ] ; then
                docmd epm install --allow-remove rpm apt $(get_fix_release_pkg "$FROM") || fatal
            fi
            __switch_repo_to $TO
            docmd epm install --allow-remove rpm apt $(get_fix_release_pkg --force "$TO") || fatal "Check the errors and run '# epm release-upgrade' again"
            end_change_alt_repo
            __do_upgrade
            __check_system "$TO"
            docmd epm update-kernel || fatal
            info "Run epm release-upgrade again for update to p9"
            ;;
        upgrade_c8)
            confirm_info 'Upgrade $DISTRNAME from $FROM to $TO ...'
            if [ -z "$repo_already_switched" ] ; then
                docmd epm install --allow-remove rpm apt $(get_fix_release_pkg "$FROM") || fatal
            fi
            __switch_repo_to $TO
            docmd epm install --allow-remove rpm apt $(get_fix_release_pkg --force "$TO") || fatal "Check the errors and run '# epm release-upgrade' again"
            end_change_alt_repo
            __do_upgrade
            __check_system "$TO"
            docmd epm update-kernel || fatal
            ;;
        switch_p8_to_c8)
            confirm_info 'Upgrade $DISTRNAME from $FROM to $TO ...'
            if [ -z "$repo_already_switched" ] ; then
                docmd epm install --allow-remove rpm apt $(get_fix_release_pkg "$FROM") || fatal
            fi
            __switch_repo_to $TO
            docmd epm install --allow-remove rpm apt $(get_fix_release_pkg --force "$TO") || fatal "Check the errors and run '# epm release-upgrade' again"
            if epm installed libcrypt ; then
                # glibc-core coflicts libcrypt
                docmd epm downgrade apt pam pam0_passwdqc glibc-core libcrypt- || fatal
            fi
            docmd epm $non_interactive $force_yes downgrade || fatal
            end_change_alt_repo
            __do_upgrade
            __check_system "$TO"
            docmd epm update-kernel || fatal
            ;;
        upgrade_p9)
            confirm_info 'Upgrade $DISTRNAME from $FROM to $TO ...'
            if [ -z "$repo_already_switched" ] ; then
                docmd epm install --allow-remove rpm apt $(get_fix_release_pkg "$FROM") || fatal
                info "Workaround for https://bugzilla.altlinux.org/show_bug.cgi?id=35492 ..."
                if epm installed gdb >/dev/null ; then
                    docmd epm remove gdb || fatal
                fi
            fi
            __switch_repo_to $TO
            end_change_alt_repo
            __do_upgrade
            docmd epm install --allow-remove rpm apt $(get_fix_release_pkg --force "$TO") || fatal "Check the errors and run '# epm release-upgrade' again"
            __check_system "$TO"
            docmd epm update-kernel || fatal
            info "Run epm release-upgrade again for update to p10"
            ;;
        upgrade_p10)
            confirm_info 'Upgrade $DISTRNAME from $FROM to $TO ...'
            if [ -z "$repo_already_switched" ] ; then
                info "Upgrade all packages to current $FROM repository"
                __do_upgrade
                docmd epm install --allow-remove rpm apt $(get_fix_release_pkg "$FROM") || fatal
                if [ $TO = "p11" ]; then __p11_upgrade_fix; fi
            fi
            __switch_repo_to $TO
            end_change_alt_repo
            __do_upgrade
            docmd epm install --allow-remove rpm apt $(get_fix_release_pkg "$TO") || fatal "Check the errors and run '# epm release-upgrade' again"
            __check_system "$TO"
            docmd epm update-kernel -t std-def || fatal
            ;;
        upgrade_p11)
            confirm_info 'Upgrade $DISTRNAME from $FROM to $TO ...'
            if [ -z "$repo_already_switched" ] ; then
                info "Upgrade all packages to current $FROM repository"
                __do_upgrade
                docmd epm install --allow-remove rpm apt $(get_fix_release_pkg "$FROM") || fatal
                __p11_upgrade_fix
            fi
            __switch_repo_to $TO
            end_change_alt_repo
            __do_upgrade
            docmd epm install --allow-remove rpm apt $(get_fix_release_pkg "$TO") || fatal "Check the errors and run '# epm release-upgrade' again"
            __check_system "$TO"
            # will update to kernel 6.6
            docmd epm update-kernel -t 6.12 || fatal
            ;;
        upgrade_c10)
            confirm_info 'Upgrade $DISTRNAME from $FROM to $TO ...'
            if [ -z "$repo_already_switched" ] ; then
                info "Upgrade all packages to current $FROM repository"
                __do_upgrade
                docmd epm install --allow-remove rpm apt $(get_fix_release_pkg "$FROM") || fatal
                #__p11_upgrade_fix
            fi
            __switch_repo_to $TO
            end_change_alt_repo
            __do_upgrade
            docmd epm install --allow-remove altlinux-release-$TO altlinux-release-$FROM-
            docmd epm install --allow-remove rpm apt $(get_fix_release_pkg "$TO") || fatal "Check the errors and run '# epm release-upgrade' again"
            __check_system "$TO"
            # will update to kernel 6.6
            docmd epm update-kernel || fatal
            ;;
        downgrade_p8)
            confirm_info 'Downgrade $DISTRNAME from $FROM to $TO ...'
            if [ -z "$repo_already_switched" ] ; then
                docmd epm install --allow-remove $(get_fix_release_pkg "$FROM")
            fi
            __switch_repo_to $TO
            docmd epm downgrade --allow-remove rpm apt $(get_fix_release_pkg --force "$TO") || fatal "Check the errors and run '# epm release-upgrade' again"
            if epm installed libcrypt >/dev/null ; then
                # glibc-core coflicts libcrypt
                docmd epm downgrade apt rpm pam pam0_passwdqc glibc-core libcrypt- || fatal
            fi
            docmd epm $force_yes $non_interactive downgrade || fatal "Check the error and run '# epm downgrade'"
            end_change_alt_repo
            __check_system "$TO"
            docmd epm upgrade || fatal
            ;;
        downgrade_to_c8)
            confirm_info 'Downgrade $DISTRNAME from $FROM to $TO ...'
            if [ -z "$repo_already_switched" ] ; then
                docmd epm install --allow-remove $(get_fix_release_pkg "$FROM")
            fi
            __switch_repo_to $TO
            docmd epm downgrade --allow-remove rpm apt $(get_fix_release_pkg --force "$TO") || fatal "Check the errors and run '# epm release-upgrade' again"
            #if epm installed libcrypt >/dev/null ; then
            #    # glibc-core coflicts libcrypt
            #    docmd epm downgrade apt rpm pam pam0_passwdqc glibc-core libcrypt- || fatal
            #fi
            docmd epm $force_yes $non_interactive downgrade || fatal "Check the error and run '# epm downgrade'"
            end_change_alt_repo
            __check_system "$TO"
            docmd epm upgrade || fatal
            ;;
        downgrade_p9)
            confirm_info 'Downgrade $DISTRNAME from $FROM to $TO ...'
            if [ -z "$repo_already_switched" ] ; then
                docmd epm install --allow-remove $(get_fix_release_pkg "$FROM")
            fi
            __switch_repo_to $TO
            docmd epm downgrade --allow-remove rpm apt $(get_fix_release_pkg --force "$TO") || fatal "Check the errors and run '# epm release-upgrade' again"
            docmd epm $force_yes $non_interactive downgrade || fatal "Check the error and run '# epm downgrade'"
            end_change_alt_repo
            __check_system "$TO"
            docmd epm upgrade || fatal
            ;;
        downgrade_rolling)
            confirm_info 'Downgrade $DISTRNAME from $FROM to $TO ...'
            if [ -z "$repo_already_switched" ] ; then
                docmd epm install --allow-remove $(get_fix_release_pkg "$FROM")
                if [ $TO = "p11" ]; then __sisyphus_downgrade_fix; fi
            fi
            __switch_repo_to $TO
            docmd epm downgrade --allow-remove rpm apt $(get_fix_release_pkg --force "$TO") || fatal "Check the errors and run '# epm release-upgrade' again"
            docmd epm $force_yes $non_interactive downgrade || fatal "Check the error and run '# epm downgrade'"
            end_change_alt_repo
            __check_system "$TO"
            docmd epm upgrade || fatal
            ;;
        upgrade_p11_to_deferred)
            confirm_info 'Upgrade $DISTRNAME from $FROM to $TO ...'
            if [ -z "$repo_already_switched" ] ; then
                info 'Upgrade all packages to current $FROM repository'
                __do_upgrade
                docmd epm install --allow-remove rpm apt $(get_fix_release_pkg "$FROM") || fatal
                __p11_upgrade_fix
            fi
            __switch_repo_to $TO
            [ -s /etc/rpm/macros.d/p10 ] && rm -fv /etc/rpm/macros.d/p10
            [ -s /etc/rpm/macros.d/p11 ] && rm -fv /etc/rpm/macros.d/p11
            end_change_alt_repo
            __do_upgrade
            # apt-conf-sisyphus may overwrite sources.list during upgrade, restore Deferred URLs
            __switch_repo_to $TO
            docmd epm install --allow-remove rpm apt $(get_fix_release_pkg --force "$TO") || fatal
            __switch_repo_to "$TO"
            __check_system "$TO"
            docmd epm update-kernel || fatal
            ;;
        downgrade_ximper)
            # Keep Ximper's apt-conf-deferred, branding and metapackages.
            confirm_info 'Downgrade $DISTRNAME from $FROM to $TO ...'
            __switch_repo_to "$TO"
            end_change_alt_repo
            docmd epm $force_yes $non_interactive --no-remove downgrade || fatal "Check the error and run '# epm downgrade'"
            docmd epm --no-remove update-kernel || fatal
            ;;
        switch_rolling)
            confirm_info 'Upgrade $DISTRNAME from $FROM to $TO ...'
            if [ -z "$repo_already_switched" ] ; then
                docmd epm install --allow-remove rpm apt $(get_fix_release_pkg "$FROM") || fatal
                docmd epm upgrade || fatal
                # TODO: epm_reposwitch??
                __replace_alt_version_in_repo "$FROM/branch/" "Sisyphus/"
            fi
            __switch_repo_to $TO
            [ -s /etc/rpm/macros.d/p10 ] && rm -fv /etc/rpm/macros.d/p10
            [ -s /etc/rpm/macros.d/p11 ] && rm -fv /etc/rpm/macros.d/p11
            __epm_ru_update || fatal
            docmd epm fix || fatal
            docmd epm install --allow-remove $(get_fix_release_pkg --force "$TO") || fatal "Check the errors and run '# epm release-upgrade' again"
            [ "$TO" != "Deferred" ] || __switch_repo_to "$TO"
            #local ADDPKG
            #ADDPKG=$(epm -q --short make-initrd sssd-ad 2>/dev/null)
            #docmd epm install librpm7 librpm rpm apt $ADDPKG $(get_fix_release_pkg --force "$TO") ConsoleKit2- || fatal "Check an error and run again"
            end_change_alt_repo
            docmd epm $force_yes $non_interactive upgrade || fatal "Check the error and run '# epm release-upgrade' again or just '# epm upgrade'"
            [ "$TO" != "Deferred" ] || __switch_repo_to "$TO"
            docmd epm $force_yes $non_interactive downgrade || fatal "Check the error and run '# epm downgrade'"
            __check_system "$TO"
            docmd epm update-kernel || fatal
            ;;
    esac
    docmd epm clean
    docmd epm update
}

__is_container_or_chroot()
{
    if is_command systemd-detect-virt ; then
        a='' systemd-detect-virt --quiet --container && return 0
        a='' systemd-detect-virt --quiet --chroot && return 0
        return 1
    fi
    [ -f /.dockerenv ] || [ -f /run/.containerenv ] && return 0
    grep -qa "^container=" /proc/1/environ 2>/dev/null
}

__fedora_release_upgrade()
{
    local RELEASEVER="$1"
    [ -n "$RELEASEVER" ] || RELEASEVER=$(($DISTRVERSION + 1))

    info "Check https://fedoraproject.org/wiki/DNF_system_upgrade for an additional info"
    #docmd epm install epel-release yum-utils
    sudocmd $DNFCMD $(subst_option non_interactive -y) --refresh upgrade || fatal
    #sudocmd $DNFCMD clean all

    if [ -n "$offline_upgrade" ] && __is_container_or_chroot ; then
        fatal "Offline upgrade is not possible in a container or chroot (there is no boot), run without --offline to upgrade the running system."
    fi

    confirm_info 'Upgrade to $DISTRNAME/$RELEASEVER'

    # --allowerasing is needed for replaced packages (python3-protobuf in Fedora 45, rhbz#2530520)
    if [ -z "$offline_upgrade" ] ; then
        sudocmd $DNFCMD distro-sync --refresh --releasever=$RELEASEVER --allowerasing $(subst_option non_interactive -y) || fatal
        info "You can run '# epm autoorphans' to remove orphaned packages"
        return
    fi

    # system-upgrade is built in dnf5
    [ "$PMTYPE" = "dnf-rpm" ] && assure_exists dnf-plugin-system-upgrade
    sudocmd $DNFCMD system-upgrade download --refresh --releasever=$RELEASEVER --allowerasing $(subst_option non_interactive -y) || fatal
    info "You can run '# epm autoorphans' after the upgrade to remove orphaned packages"
    local rebootcmd="$DNFCMD system-upgrade reboot"
    [ "$PMTYPE" = "dnf5-rpm" ] && rebootcmd="$DNFCMD offline reboot"
    # the upgrade is installed during reboot
    if [ -z "$non_interactive" ] && confirm "Reboot now to install the upgrade? [y/N]" ; then
        sudocmd $rebootcmd
    else
        info 'Run # $rebootcmd to reboot and install the upgrade'
    fi
}

epm_release_upgrade()
{
    local offline_upgrade=''
    local i
    for i in "$@" ; do
        shift
        case "$i" in
            --offline)
                offline_upgrade=1
                ;;
            *)
                set -- "$@" "$i"
                ;;
        esac
    done

    assure_root
    assure_safe_run
    info "Starting upgrade/switch whole system to other release"
    info "Check also http://wiki.etersoft.ru/Admin/UpdateLinux"

    cd / || fatal
    # TODO: it is possible eatmydata does not do his work
    export EPMNOEATMYDATA=1

    case $BASEDISTRNAME in
    "alt")
        [ "$PMTYPE" = "apt-rpm" ] || fatal 'Release switching on ALT is supported only with apt-rpm (not $PMTYPE) yet'
        [ "$FULLDISTRNAME" = "ALT Atomic" ] && fatal "Use epm upgrade for update to the new image."
        DISTRVERSION="$(__normalize_alt_release "$DISTRVERSION")"

        # TODO: remove this hack (or move it to distro_info)
        # try to detect current release by repo
        if [ "$DISTRVERSION" = "Sisyphus" ] || [ "$DISTRVERSION" = "Deferred" ] || [ -z "$DISTRVERSION" ] ; then
            local dv
            dv="$(__detect_alt_release_by_repo)"
            if [ -n "$dv" ] && [ "$dv" != "$DISTRVERSION" ] ; then
                DISTRVERSION="$dv"
                info 'Detected running $DISTRNAME $DISTRVERSION (according to using repos)'
            fi
        fi

        TARGET=""
        [ -n "$3" ] && fatal 'Too many args: $*'
        if [ -n "$2" ] ; then
            DISTRVERSION="$(__normalize_alt_release "$1")"
            info 'Force current distro version as $DISTRVERSION'
            TARGET="$2"
        elif [ -n "$1" ] ; then
            TARGET="$1"
        fi

        TARGET="$(__normalize_alt_release "$TARGET")"

        [ "$TARGET" = "Sisyphus" ] && info "Check also https://www.altlinux.org/Update/Sisyphus"
        [ "$TARGET" = "Deferred" ] && info "Check also https://www.altlinux.org/Update/Sisyphus"

        [ -n "$TARGET" ] || TARGET="$(get_next_release "$DISTRVERSION")"

        __switch_alt_to_distro "$DISTRVERSION" "$TARGET" || return
        info 'Done. The system has been successfully upgraded to the next release $TARGET.'

        return 0
        ;;
    *)
        ;;
    esac

    case $DISTRNAME in
    "AstraLinuxSE")
        info "Upgrading Astra Linux SE $DISTRVERSION ..."
        info "See also https://wiki.astralinux.ru/pages/viewpage.action?pageId=333809857"
        assure_exists astra-console-upgrade
        sudocmd astra-console-upgrade force
        return
        ;;
    "Mageia")
        epm repo remove all
        sudocmd urpmi.addmedia --distrib --mirrorlist 'http://mirrors.mageia.org/api/mageia.8.$DISTRARCH.list'
        sudocmd urpmi --auto-update $non_interactive $force
        return
        ;;
     "OpenMandrivaLx")
        #sudocmd $DNFCMD clean all
        sudocmd $DNFCMD distro-sync --allowerasing
        return
        ;;
    "ROSA")
        sudocmd $DNFCMD $(subst_option non_interactive -y) --refresh upgrade || fatal
        #sudocmd $DNFCMD clean all
        DV=$(echo "$DISTRVERSION" | sed -e "s|\..*||")
        [ "$DV" = "2021" ] && DV=12
        local RELEASEVER="$1"
        [ -n "$RELEASEVER" ] || RELEASEVER=$(($DV + 1))
        confirm_info 'Upgrade to $DISTRNAME/$RELEASEVER'
        sudocmd $DNFCMD distro-sync -y --releasever=$RELEASEVER --allowerasing
        sudocmd rpm --rebuilddb
        epm upgrade
        return
        ;;
    *)
        ;;
    esac

    case $PMTYPE in
    apt-rpm)
        #docmd epm update
        info 'Have no idea how to upgrade $DISTRNAME. It is possible you need use release-downgrade'
        ;;
    *-dpkg)
        assure_exists do-release-upgrade update-manager-core
        sudocmd do-release-upgrade
        ;;
    packagekit)
        docmd pkcon upgrade-system "$@"
        ;;
    yum-rpm)
        docmd epm install rpm yum
        sudocmd yum clean all
        info "Try do manually:"
        showcmd rpm -Uvh http://mirror.yandex.ru/fedora/linux/releases/16/Fedora/x86_64/os/Packages/fedora-release-16-1.noarch.rpm
        showcmd epm Upgrade
        ;;
    dnf-rpm|dnf5-rpm)
        if [ "$DISTRNAME/$DISTRVERSION" = "CentOS/8" ] ; then
            if [ "$1" = "RockyLinux" ] ; then
                info "https://github.com/rocky-linux/rocky-tools/tree/main/migrate2rocky/"
                confirm_info "Switch to Rocky Linux 8.x"
                cd /tmp
                docmd epm install git
                sudocmd git clone https://github.com/rocky-linux/rocky-tools.git || fatal
                sudocmd bash rocky-tools/migrate2rocky/migrate2rocky.sh -r
                exit
            fi

            if [ "$1" = "OracleLinux" ] ; then
                info "Check https://t.me/srv_admin/1630"
                confirm_info "Switch to Oracle Linux 8.x"
                cd /tmp
                docmd epm install git
                sudocmd sed -i -r \
                    -e 's!^mirrorlist=!#mirrorlist=!' \
                    -e 's!^#?baseurl=http://(mirror|vault).centos.org/\$contentdir/\$releasever/!baseurl=https://dl.rockylinux.org/vault/centos/8.5.2111/!i' \
                        /etc/yum.repos.d/CentOS-*.repo
                sudocmd git clone https://github.com/oracle/centos2ol.git || fatal
                a= bash centos2ol/centos2ol.sh
                exit
            fi

            info "Check https://www.cyberciti.biz/howto/upgrade-migrate-from-centos-8-to-centos-stream-conversion/"
            confirm_info "Switch to CentOS Stream?"
            sudocmd sed -i -r \
                    -e 's!^mirrorlist=!#mirrorlist=!' \
                    -e 's!^#?baseurl=http://(mirror|vault).centos.org/\$contentdir/\$releasever/!baseurl=https://dl.rockylinux.org/vault/centos/8.5.2111/!i' \
                        /etc/yum.repos.d/CentOS-*.repo
            docmd epm install centos-release-stream
            sudocmd $DNFCMD swap centos-{linux,stream}-repos
            sudocmd $DNFCMD distro-sync
            info "You can run '# epm autoorphans' to remove orphaned packages"
            exit
        fi

        if [ "$DISTRNAME" = "RockyLinux" ] ; then
            sudocmd $DNFCMD $(subst_option non_interactive -y) --refresh upgrade || fatal
            #sudocmd $DNFCMD clean all

            DV=$(echo "$DISTRVERSION" | sed -e "s|\..*||")
            local RELEASEVER="$1"
            [ -n "$RELEASEVER" ] || RELEASEVER=$(($DV + 1))
            confirm_info 'Upgrade to $DISTRNAME/$RELEASEVER'

            local ROCKY_URL="https://download.rockylinux.org/pub/rocky/$RELEASEVER/BaseOS/x86_64/os/Packages/r"
            info 'Upgrading Rocky Linux repositories from $DV to $RELEASEVER ...'
            epm install "$ROCKY_URL/rocky-gpg-keys*.rpm" || fatal
            sudocmd rpm --import "/etc/pki/rpm-gpg/RPM-GPG-KEY-Rocky-$RELEASEVER"

            epm install --nodeps "$ROCKY_URL/rocky-repos*.rpm" "$ROCKY_URL/rocky-release*.rpm" || fatal
            sudocmd $DNFCMD distro-sync -y --releasever=$RELEASEVER --allowerasing --setopt=deltarpm=false
            sudocmd rpm --rebuilddb
            epm upgrade
            info "You can run '# epm autoorphans' to remove orphaned packages"
            info "Use # $DNFCMD module reset <module> to resolve 'nothing provides module' error"
            exit
        fi

        __fedora_release_upgrade "$1"
        ;;
    zypper-rpm)
        docmd epm repolist
        # TODO: move to distro related upgrade
        # sudocmd zypper rr <номер_репозитория>
        showcmd rr N
        showcmd epm ar http://mirror.yandex.ru/opensuse/distribution/11.1/repo/oss 11.1oss
        showcmd zypper ref
        docmd epm update
        docmd epm install rpm zypper
        docmd epm upgrade
        ;;
    pacman)
        docmd epm Upgrade
        ;;
    conary)
        docmd epm Upgrade
        ;;
    emerge)
        docmd epm Upgrade
        ;;
    guix)
        sudocmd guix pull --verbose
        ;;
    *)
        fatal 'Have no suitable command for $PMTYPE in epm_release_upgrade()'
        ;;
    esac

}

# File bin/epm-remove:


RPMISNOTINSTALLED=202

__check_rpm_e_result()
{
    grep -q "is not installed" $1 && return $RPMISNOTINSTALLED
    return $2
}


epm_remove_low()
{
    [ -z "$1" ] && return

    warmup_lowbase

    case $PMTYPE in
        *-rpm)
            cd /tmp || fatal
            __epm_check_vendor $@
            set_sudo
            store_output sudocmd rpm -ev $noscripts $nodeps $@
            # rpm returns number of packages if failed on removing
            __check_rpm_e_result $RC_STDOUT $?
            RES=$?
            clean_store_output
            cd - >/dev/null
            return $RES ;;
        *-dpkg|-dpkg)
            [ -n "$noscripts" ] && warning 'Option --noscripts is not supported for deb packages (dpkg has no such option), package scripts will be run.'
            # shellcheck disable=SC2046
            sudocmd dpkg --purge $(subst_option nodeps --force-all) $(subst_option force --force-remove-reinstreq)  $(print_name "$@")
            return ;;
        pkgsrc)
            sudocmd pkg_delete -r $@
            return ;;
        pkgng)
            sudocmd pkg delete -R $@
            return ;;
        emerge)
            sudocmd emerge --unmerge $@
            return ;;
        pacman)
            sudocmd pacman $(subst_option non_interactive --noconfirm) -R $@
            return ;;
        eopkg)
            sudocmd eopkg $(subst_option nodeps --ignore-dependency) remove $@
            return ;;
        pisi)
            sudocmd pisi $(subst_option nodeps --ignore-dependency) remove $@
            return ;;
        appget|winget)
            sudocmd $PMTYPE uninstall $@
            return ;;
        slackpkg)
            sudocmd /sbin/removepkg $@
            return ;;
    esac
    return 1
}

epm_remove_names()
{
    [ -z "$1" ] && return

    # check backend:package syntax (snap:pkg, nix:pkg)
    if __has_backend_syntax "$@" ; then
        __process_backend_arguments epm_remove_names "$@"
        return
    fi

    warmup_bases

    local APTOPTIONS="$(subst_option non_interactive -y)"

    case $PMTYPE in
        apt-dpkg)
            sudocmd apt-get remove --purge $APTOPTIONS $@
            return ;;
        apm-rpm)
            sudocmd apm system remove $@
            return ;;
        aptitude-dpkg)
            sudocmd aptitude purge $@
            return ;;
        apt-rpm)
            sudocmd apt-get remove $APTOPTIONS $@
            return ;;
        packagekit)
            docmd pkcon remove $@
            return ;;
        deepsolver-rpm)
            sudocmd ds-remove $@
            return ;;
        urpm-rpm)
            sudocmd urpme $@
            return ;;
        pkgsrc) # without dependencies
            sudocmd pkg_delete $@
            return ;;
        pkgng)
            sudocmd pkg delete -R $@
            return ;;
        emerge)
            #sudocmd emerge --unmerge $@
            sudocmd emerge -aC $@
            return ;;
        pacman)
            sudocmd pacman -Rc $@
            return ;;
        yum-rpm)
            sudocmd yum remove $@
            return ;;
        dnf-rpm|dnf5-rpm)
            sudocmd_dnf remove $@
            return ;;
        snappy)
            sudocmd snappy uninstall $@
            return ;;
        zypper-rpm)
            sudocmd zypper remove --clean-deps $@
            return ;;
        mpkg)
            sudocmd mpkg remove $@
            return ;;
        eopkg)
            sudocmd eopkg $(subst_option nodeps --ignore-dependency) remove $@
            return ;;
        stplr)
            sudocmd stplr remove $@
            return ;;
        pisi)
            sudocmd pisi $(subst_option nodeps --ignore-dependency) remove $@
            return ;;
        conary)
            sudocmd conary erase $@
            return ;;
        npackd)
            sudocmd npackdcl remove --package=$1
            return ;;
        nix)
            sudocmd nix-env --uninstall $@
            return ;;
        apk)
            sudocmd apk del $@
            return ;;
        guix)
            sudocmd guix package -r $@
            return ;;
        android)
            sudocmd pm uninstall $@
            return ;;
        termux-pkg)
            sudocmd pkg uninstall $@
            return ;;
        choco)
            sudocmd choco uninstall $@
            return ;;
        slackpkg)
            sudocmd /usr/sbin/slackpkg remove $@
            return ;;
        homebrew)
            docmd brew remove $@
            return ;;
        aptcyg)
            sudocmd apt-cyg remove $@
            return ;;
        xbps)
            sudocmd xbps remove -R $@
            return ;;
        appget|winget)
            sudocmd $PMTYPE uninstall $@
            return ;;
        opkg)
            # shellcheck disable=SC2046
            sudocmd opkg $(subst_option force -force-depends) remove $@
            return ;;
        *)
            fatal 'Have no suitable command for $PMTYPE in epm_remove_names()'
            ;;
    esac
}

epm_remove_nonint()
{
    warmup_bases

    case $PMTYPE in
        apt-dpkg)
            sudocmd apt-get -y remove --purge $@
            return ;;
        aptitude-dpkg)
            sudocmd aptitude -y purge $@
            return ;;
        apt-rpm)
            sudocmd apt-get -y remove $@
            return ;;
        packagekit)
            docmd pkcon remove --noninteractive $@
            return ;;
        urpm-rpm)
            sudocmd urpme --auto $@
            return ;;
        pacman)
            sudocmd pacman -Rc --noconfirm $@
            return ;;
        yum-rpm)
            sudocmd yum -y remove $@
            return ;;
        dnf-rpm|dnf5-rpm)
            sudocmd $DNFCMD remove --assumeyes $@
            return ;;
        zypper-rpm)
            sudocmd zypper --non-interactive remove --clean-deps $@
            return ;;
        slackpkg)
            sudocmd /usr/sbin/slackpkg -batch=on -default_answer=yes remove $@
            return ;;
        pkgng)
            sudocmd pkg delete -y -R $@
            return ;;
        opkg)
            sudocmd opkg -force-defaults remove $@
            return ;;
        eopkg)
            sudocmd eopkg $(subst_option nodeps --ignore-dependency) --yes-all remove $@
            return ;;
        stplr)
            sudocmd stplr remove -y $@
            return ;;
        pisi)
            sudocmd pisi $(subst_option nodeps --ignore-dependency) --yes-all remove $@
            return ;;
        appget|winget)
            sudocmd $PMTYPE uninstall -s $@
            return ;;
        xbps)
            sudocmd xbps remove -y $@
            return ;;
    esac
    return 5
}

epm_print_remove_command()
{
    case $PMTYPE in
        *-rpm)
            echo "rpm -ev $nodeps $*"
            ;;
        *-dpkg)
            echo "dpkg -P $*"
            ;;
        packagekit-*)
            echo "pkcon remove --noninteractive $*"
            ;;
        pkgsrc)
            echo "pkg_delete -r $*"
            ;;
        pkgng)
            echo "pkg delete -R $*"
            ;;
        pacman)
            echo "pacman -R $*"
            ;;
        emerge)
            echo "emerge --unmerge $*"
            ;;
        slackpkg)
            echo "/sbin/removepkg $*"
            ;;
        opkg)
            echo "opkg remove $*"
            ;;
        eopkg)
            echo "eopkg remove $*"
            ;;
        pisi)
            echo "pisi remove $*"
            ;;
        aptcyg)
            echo "apt-cyg remove $*"
            ;;
        xbps)
            echo "xbps remove -y $*"
            ;;
        appget|winget)
            echo "$PMTYPE uninstall -s $*"
            ;;
        *)
            fatal 'Have no suitable appropriate remove command for $PMTYPE in epm_remove_nonint()'
            ;;
    esac
}


epm_remove()
{
    if [ -n "$show_command_only" ] ; then
        epm_print_remove_command $pkg_filenames
        return
    fi

    # handle backend:package syntax directly
    if echo "$pkg_names" | grep -q -E '(^| )[a-z][a-z][a-z]*:' ; then
        epm_remove_names $pkg_names
        return
    fi

    # TODO: add support for --no-scripts to all cases

    if [ "$BASEDISTRNAME" = "alt" ] ; then
        if is_taskarg "$pkg_names" ; then
            pkg_names="$(get_task_packages $pkg_names)"
        fi
    fi

    if [ -n "$manual_requires" ] ; then
        local pkg_names="$pkg_names $(short=1 epm_requires $pkg_names)"
    fi

    # TODO: fix pkg_names override
    # get full package name(s) from the package file(s)
    [ -n "$pkg_files" ] && pkg_names="$pkg_names $(epm query $pkg_files)"
    pkg_files=''

    if [ -z "$pkg_names" ] ; then
        warning "no package(s) to remove."
        return
    fi
    # remove according current arch (if x86_64) by default
    pkg_names="$(echo $pkg_names | exp_with_arch_suffix)"

    if [ -n "$dryrun" ] ; then
        info "Packages for removing:"
        echo "$pkg_names"
        case $PMTYPE in
            apt-rpm)
                nodeps="--test"
                APTOPTIONS="--simulate"
                ;;
            dnf-rpm|dnf5-rpm)
                nodeps="--test"
                ;;
            apt-dpkg)
                nodeps="--simulate"
                APTOPTIONS="--simulate"
                ;;
            *)
                fatal 'don'\''t yet support --simulate for $PMTYPE'
                return
                ;;
        esac
    fi

    if [ -n "$skip_missed" ] ; then
        pkg_names="$(get_only_installed_packages $pkg_names)"
    fi

    # resolve virtual package names to real installed package names
    pkg_names="$(resolve_virtual_packages $pkg_names)"

    epm_remove_low $pkg_names && return
    local STATUS=$?

    # if rpm says packages are not installed, check if they are virtual
    # don't escalate to hi level package manager for truly missing packages
    # see https://github.com/Etersoft/eepm/issues/236
    if [ "$STATUS" = "$RPMISNOTINSTALLED" ] ; then
        if [ -z "$(get_only_installed_packages $pkg_names)" ] ; then
            return $STATUS
        fi
    fi

    if [ -n "$direct" ] || [ -n "$nodeps" ] ; then
        [ -n "$force" ] || return $STATUS
    fi

    # TODO: FIX
    # нужно удалить все пакеты, которые зависят от удаляемого
    if [ -n "$noscripts" ] ; then
        #warning "It is not recommended to remove a few packages with disabled scripts simultaneously."
        fatal "We can't allow packages removing on hi level when --noscripts is used."
    fi

    # get package name for hi level package management command (with version if supported and if possible)
    pkg_names=$(__epm_get_hilevel_name $pkg_names)

    if [ -n "$non_interactive" ] ; then
        epm_remove_nonint $pkg_names
        local RET=$?
        # if not separate command, use usual command
        [ "$RET" = "5" ] || return $RET
    fi

    epm_remove_names $pkg_names
}

# File bin/epm-remove_old_kernels:


epm_remove_old_kernels()
{

    warmup_bases

    case $BASEDISTRNAME in
    "alt")
        if ! __alt_has_installed_kernels && [ "$1" != "-h" ] && [ "$1" != "--help" ] ; then
            info "No installed kernel packages, skipping cleaning"
            return
        fi
        epm_alt_remove_old_kernels "$@" || return

        [ -n "$dryrun" ] && return

        # remove unused nvidia drivers
        if is_command nvidia-clean-driver ; then
            if [ -n "$non_interactive" ] ; then
                yes | sudocmd nvidia-clean-driver
            else
                sudocmd nvidia-clean-driver
            fi
        fi

        return ;;
    esac

    case $DISTRNAME in
    Ubuntu)
        if ! __epm_query_package linux-image >/dev/null ; then
            info "No installed kernel packages, skipping cleaning"
            return
        fi
        info "Note: it is enough to use eepm autoremove for old kernel removing..."
        info "Check also http://ubuntuhandbook.org/index.php/2016/05/remove-old-kernels-ubuntu-16-04/"
        # http://www.opennet.ru/tips/2980_ubuntu_apt_clean_kernel_packet.shtml
        case $DISTRVERSION in
        10.04|12.04|14.04|15.04|15.10)
            assure_exists purge-old-kernels bikeshed
            ;;
        *)
            # since Ubuntu 16.04
            assure_exists purge-old-kernels byobu
            ;;
        esac
        sudocmd purge-old-kernels "$@"
        return ;;
    Gentoo)
        sudocmd emerge -P gentoo-sources
        return ;;
    VoidLinux)
        sudocmd vkpurge rm all
        return ;;
    esac

    case $PMTYPE in
    *)
        fatal 'Have no suitable command for $PMTYPE in epm_remove_old_kernels()'
        ;;
    esac
}

# File bin/epm-removerepo:



__apt_delete_repo_line()
{
    local repo="$1"

    local sc="sudorun"
    [ -n "$verbose" ] && sc="sudocmd"

    # touch file only when it is needed
    grep -q -F "$repo" "$APT_SOURCES_LIST" || return
    $sc sed -i -e "\|$(sed_escape "$repo")|d" "$APT_SOURCES_LIST"
}


__epm_removerepo_apt()
{
    local repo="$*"
    [ -n "$repo" ] || fatal "empty repo name"

    if [ -n "$dryrun" ] ; then
        echo "$repo"
        return
    fi

    # main sources.list: delete lines (first, so disable won't touch it)
    __apt_delete_repo_line "$repo"

    # sources.list.d: comment lines instead of deleting
    docmd epm repo disable "^$repo" 2>/dev/null

    return 0
}


__epm_grep_repo_list()
{
    if [ "$1" = "all" ] ; then
        epm --quiet repo list
        return
    fi
    # use --regexp for raw regex patterns
    while [ -n "$1" ] ; do
        epm --quiet --regexp repo list "$1"
        shift
    done
}

__epm_removerepo_alt_grepremove()
{
    local rl

    rl="$(__epm_grep_repo_list "$@" 2>/dev/null)"
    if [ -z "$rl" ] ; then
        # not an error - repo may be already removed (idempotency)
        [ -n "$verbose" ] && info 'Repo '$*' is not in the repos list'
        return 0
    fi

    echo "$rl" | while read rp ; do
        __epm_removerepo_apt "$rp"
    done
}

__epm_removerepo_alt()
{
    local repo="$*"
    [ -n "$repo" ] || fatal "No such repo or task. Use epm repo remove <regexp|autoimports|archive|tasks|TASKNUMBER>"

    if is_taskarg $repo ; then
        local arg tn
        for arg in $repo ; do
            is_taskarg "$arg" || continue
            tn=$(get_tasknumber_from_arg "$arg")
            showcmd epm repo remove $tn
            __epm_removerepo_alt_grepremove " repo/$tn/" "/tasks/$tn " "/$tn[ /]build/repo"
        done
        return
    fi

    local branch="$(echo "$DISTRVERSION" | tr "[:upper:]" "[:lower:]")"

    case "$1" in
        autoimports)
            info "removing autoimports repo"
            [ -n "$DISTRVERSION" ] || fatal "Empty DISTRVERSION"
            repo="autoimports/$DISTRVERSION"
            __epm_removerepo_alt_grepremove "$repo/"
             ;;
        archive)
            info "removing archive repos"
            __epm_removerepo_alt_grepremove "archive/"
            ;;
        korinf)
            info "removing korinf repo"
            __epm_removerepo_alt_grepremove "Korinf/"
            ;;
        cdroms)
            info "removing cdroms entries"
            __epm_removerepo_alt_grepremove "/^[[:space:]]*rpm[[:space:]]+cdrom:/" "/^cdrom(s)?$/"
            ;;
        tasks)
            info "removing tasks' repos"
            __epm_removerepo_alt_grepremove " repo/[0-9]+/" "/tasks/[0-9]+ " "/[0-9]+[ /]build/repo"
            ;;
        task)
            shift
            __epm_removerepo_alt_grepremove " repo/$1/" "/tasks/$1 " "/$1[ /]build/repo"
            ;;
        all)
            info "removing all repos"
            __epm_removerepo_alt_grepremove "all"
            ;;
        -*)
            fatal "epm removerepo: no options are supported"
            ;;
        *)
            if echo "$*" | grep -q "^rpm" ; then
                __epm_removerepo_apt "$*"
            else
                info "removing with grep by '$*'"
                # TODO: switch to $@ and use epm repo remove instead of __epm_removerepo_alt_grepremove
                __epm_removerepo_alt_grepremove "$*"
            fi
            ;;
    esac

}

__epm_removerepo_dnf_section()
{
    local file="$1"
    local id="$2"
    local tmpfile
    tmpfile=$(mktemp) || fatal
    remove_on_exit $tmpfile
    awk -v id="$id" '/^\[.*\]/ { skip = ($0 == "[" id "]") } !skip' "$file" >$tmpfile
    if grep -q "^\[" $tmpfile ; then
        chmod 644 $tmpfile
        sudocmd cp $tmpfile "$file"
    else
        sudocmd rm -f "$file"
    fi
}

__epm_removerepo_dnf()
{
    local repo f found
    for repo in "$@" ; do
        if [ "$repo" = "all" ] ; then
            info "removing all repos"
            for f in /etc/yum.repos.d/*.repo ; do
                [ -e "$f" ] || continue
                sudocmd rm -f "$f"
            done
            continue
        fi

        if [ "$BASEDISTRNAME" = "alt" ] ; then
            # task repos (APT-RPM) added with epm repo add <task number>
            case "$repo" in
                tasks|task)
                    for f in /etc/yum.repos.d/task-[0-9]*.repo ; do
                        [ -e "$f" ] || continue
                        sudocmd rm -f "$f"
                    done
                    continue
                    ;;
                [0-9]*)
                    if [ -e "/etc/yum.repos.d/task-$repo.repo" ] ; then
                        sudocmd rm -f "/etc/yum.repos.d/task-$repo.repo"
                        continue
                    fi
                    ;;
            esac
            case "$repo" in
                archive|cdroms|autoimports|korinf|[0-9]*)
                    info 'Skipping $repo: it is not supported for $PMTYPE'
                    continue
                    ;;
            esac
        fi

        found=''
        for f in /etc/yum.repos.d/$repo.repo /etc/yum.repos.d/alt-$repo.repo ; do
            [ -e "$f" ] || continue
            sudocmd rm -f "$f"
            found=1
        done
        [ -n "$found" ] && continue

        for f in /etc/yum.repos.d/*.repo ; do
            grep -q -F "[$repo]" "$f" 2>/dev/null || continue
            __epm_removerepo_dnf_section "$f" "$repo"
            found=1
        done
        # not an error - repo may be already removed (idempotency)
        [ -n "$found" ] || info 'Repo $repo is not found in /etc/yum.repos.d'
    done
    return 0
}

epm_removerepo()
{

case "$1" in
    copr/*)
        local owner_project="$(echo "$1" | sed 's|^copr/||')"
        case $PMTYPE in
            dnf-rpm|dnf5-rpm)
                sudocmd $DNFCMD copr disable "$owner_project"
                ;;
            yum-rpm)
                sudocmd yum copr disable "$owner_project"
                ;;
            *)
                fatal "Copr repos are only supported on Fedora/RHEL systems (dnf/yum)"
                ;;
        esac
        return
        ;;
esac

case $BASEDISTRNAME in
    "alt")
        if [ "$PMTYPE" = "apt-rpm" ] || __alt_dnf_uses_apt_sources ; then
            __epm_removerepo_alt "$@"
            return
        fi
        ;;
esac

case "$PMTYPE:$1" in
    yum-rpm:all)
        __epm_removerepo_dnf "$@"
        return
        ;;
esac

case $BASEDISTRNAME in
    "astra")
        # handle "all" and pattern-based removal
        case "$1" in
            all)
                info "removing all repos"
                __epm_removerepo_alt_grepremove "all"
                ;;
            *)
                __epm_removerepo_apt "$@"
                ;;
        esac
        return
        ;;
esac;

case $PMTYPE in
    apt-dpkg)
        local files
        files="$(__find_deb822_files_by_pattern "$1")"
        if [ -n "$files" ] ; then
            assure_root
            echo "$files" | while read f ; do
                __deb822_remove "$f"
            done
        else
            assure_exists apt-add-repository software-properties-common
            # FIXME: it is possible there is troubles to pass the args
            sudocmd apt-add-repository --remove "$*"
            info "Check file /etc/apt/sources.list if needed"
        fi
        ;;
    aptitude-dpkg)
        info "You need remove repo from /etc/apt/sources.list"
        ;;
    yum-rpm)
        assure_exists yum-utils
        sudocmd yum-config-manager --disable "$@"
        ;;
    dnf-rpm|dnf5-rpm)
        __epm_removerepo_dnf "$@"
        ;;
    urpm-rpm)
        if [ "$1" = "all" ] ; then
            sudocmd urpmi.removemedia -av
            return
        fi
        sudocmd urpmi.removemedia "$@"
        ;;
    zypper-rpm)
        sudocmd zypper removerepo "$@"
        ;;
    emerge)
        sudocmd layman "-d$1"
        ;;
    pacman)
        info "You need remove repo from /etc/pacman.conf"
        ;;
    npackd)
        sudocmd npackdcl remove-repo --url="$*"
        ;;
    winget)
        sudocmd winget source remove "$@"
        ;;
    eopkg)
        sudocmd eopkg remove-repo "$@"
        ;;
    stplr)
        sudocmd stplr repo remove "$@"
        ;;
    pisi)
        sudocmd pisi remove-repo "$@"
        ;;
    slackpkg)
        info "You need remove repo from /etc/slackpkg/mirrors"
        ;;
    *)
        fatal 'Have no suitable command for $PMTYPE in epm_removerepo()'
        ;;
esac

}

# File bin/epm-repack:


[ -n "$EPM_REPACK_SCRIPTS_DIR" ] || EPM_REPACK_SCRIPTS_DIR="$CONFIGDIR/repack.d"

__run_alien()
{
    # Note: install epm-repack for static (package based) dependencies
    assure_exists cpio
    assure_exists alien
    assure_exists fakeroot
    assure_exists rpm

    local use_fakeroot=''
    if [ "$1" = "--fakeroot" ] ; then
        ! is_root && is_command fakeroot && use_fakeroot='fakeroot'
        shift
    fi

    local alpkg="$1"
    shift

    # cpio < 2.15: --make-directories doesn't create parent dirs for symlinks
    # workaround: inject a cpio wrapper that pre-creates dirs from RPM file list
    local cpio_ver
    cpio_ver="$(cpio --version 2>&1 | head -n1 | sed 's/.* //')"
    if [ -n "$cpio_ver" ] && [ "$(epm print compare version "$cpio_ver" "2.15")" = "-1" ] ; then
        local wrapdir
        wrapdir="$(mktemp -d)"
        remove_on_exit "$wrapdir"
        local real_cpio
        real_cpio="$(print_command_path cpio)"
        local abs_alpkg
        abs_alpkg="$(realpath "$alpkg")"
        cat > "$wrapdir/cpio" <<CPIOWRAPPER
case "\$*" in
    *--extract*)
        rpm -qpl "$abs_alpkg" 2>/dev/null | while IFS= read -r f; do
            mkdir -p ".\$(dirname "\$f")" 2>/dev/null
        done
        ;;
esac
exec $real_cpio "\$@"
CPIOWRAPPER
        chmod +x "$wrapdir/cpio"
        PATH="$wrapdir:$PATH"
    fi

    local alien_verbose="$verbose"
    [ -n "$debug" ] && alien_verbose="--veryverbose"

    if [ -n "$verbose" ] || [ -n "$debug" ] ; then
        docmd $use_fakeroot alien $alien_verbose "$@" "$alpkg"
    else
        showcmd $use_fakeroot alien "$@" "$alpkg"
        $use_fakeroot alien "$@" "$alpkg" >/dev/null
    fi
}

get_repack_script()
{
    local repackcode="$1"
    is_abs_path "$repackcode" || repackcode="$EPM_REPACK_SCRIPTS_DIR/$1.sh"
    echo "$repackcode"
}

resolve_repack_script()
{
    get_repack_script "${EPM_REPACK_SCRIPT:-$1}"
}

__epm_have_repack_rule()
{
    # FIXME: use real way (for any archive)
    local pkgname="$(epm print name for package "$1" 2>/dev/null)"
    local repackcode="$(resolve_repack_script "$pkgname")"
    [ -s "$repackcode" ]
}

__epm_check_repack_rule()
{
    # skip repacking on non ALT systems
    [ "$BASEDISTRNAME" = "alt" ] || return 1

    local i
    for i in $* ; do
        # skip for packages built with repack
        epm_status_repacked "$i" && return 1

        __epm_have_repack_rule "$i" || return 1
    done
    return 0
}

__epm_check_if_needed_repack()
{
    __epm_check_repack_rule "$@" || return
    local pkgname="$(epm print name for package "$1")"
    warning 'There is repack rule for $pkgname package. It is better install this package via epm install --repack or epm play.'
}

__epm_repack_copy()
{
    local abspkg="$1"
    local target="$2"

    # skip if source and target are the same file
    [ "$abspkg" -ef "$target" ] && return 0

    # if source file is not writable, try CoW or fallback to ordinal copy
    #if [ ! -w "$abspkg" ] ; then
    #    cp --reflink=auto $verbose $abspkg $target 2>/dev/null && return
    #    return
    #fi

    # If we can make symlink, we don't need CoW and hardlink
    ## firstly try CoW
    #cp --reflink=always $verbose $abspkg $target 2>/dev/null && return
    # after failed CoW remained empty file
    #rm $target
    ## next try create hardlink
    #cp -l $verbose $abspkg $target 2>/dev/null && return
    # next try create symlink
    cp -s $verbose $abspkg $target 2>/dev/null && return
    # just make copy as fallback
    cp $verbose $abspkg $target && return
    fatal "Can't copy $abspkg to $target"
}


__epm_split_by_pkg_type()
{
    local type="$1"
    shift

    split_replaced_pkgs=''

    for pkg in "$@" ; do
        [ "$(get_package_type "$pkg")" = "$type" ] || return 1
        [ -e "$pkg" ] || fatal "Can't read $pkg"
        split_replaced_pkgs="$split_replaced_pkgs $pkg"
    done

    [ -n "$split_replaced_pkgs" ]
}


__check_stoplist()
{
    local pkg="$1"
    local alf="$CONFIGDIR/repackstoplist.list"
    [ -s "$alf" ] || return 1
    [ -n "$pkg" ] || return 1
    grep -E -q "^$1$" $alf
}

__convert_packrule_to_regexp()
{
    local tmpalf
    tmpalf="$(mktemp)" || fatal
    # copied from eget's filter_glob
    # check man glob
    # remove commentы and translate glob to regexp
    grep -v "^[[:space:]]*#" "$1" | grep -v "^[[:space:]]*$" | sed -e "s|\*|.*|g" -e "s|?|.|g" >$tmpalf
    echo "$tmpalf"
}

__check_packrule()
{
    local pkg="$1"
    local alf="$CONFIGDIR/packrules.list"
    [ -s "$alf" ] || return 1
    [ -n "$pkg" ] || return 1

    local tmpalf=$(__convert_packrule_to_regexp "$alf")
    remove_on_exit $tmpalf
    __PACKRULE="$(awk -v s="$pkg" 'BEGIN{FS=" "} s ~ $2  {print $1}' "$tmpalf")"
    rm $tmpalf
    [ -n "${__PACKRULE}" ]
    return
}

__prepare_source_package()
{
    local pkg="$1"

    alpkg=$(basename $pkg)
    pkgversion="$2"

    # TODO: use func for get name from deb pkg
    # TODO: epm print name from deb package
    local pkgname="$(echo $alpkg | sed -e "s|_.*||")"

    # TODO: use stoplist only for deb?
    [ -z "$force" ] && __check_stoplist $pkgname && fatal 'Please use official package instead of $alpkg repacking (It is not recommended to use --force to skip this checking.'

    SUBGENERIC=''

    if rhas "$alpkg" "\.(rpm|deb)$" ; then
        # skip packing for supported directly: rpm and deb
        return
    fi

    # skip packing if tar already prepared by pack.d (has yaml metadata)
    if rhas "$alpkg" "\.(tar|tar\.gz|tar\.bz2|tar\.xz|tgz)$" && [ -r "$pkg.eepm.yaml" ] ; then
        returntarname="$pkg"
        SUBGENERIC='tar'
        return
    fi

    # convert tarballs/AppImage/snap/flatpak to tar

    # they will fill $returntarname

    if __check_packrule "$alpkg" ; then
        __epm_pack_run_handler ${__PACKRULE} "$pkg" "$pkgversion" "$pkg_urls_downloaded"
    elif rihas "$alpkg" "\.AppImage$" ; then
        # big hack with $pkg_urls_downloaded (it can be a list, not a single url)
        __epm_pack_run_handler generic-appimage "$pkg" "$pkgversion" "$pkg_urls_downloaded"
        SUBGENERIC='appimage'
    elif rhas "$alpkg" "\.snap$" ; then
        __epm_pack_run_handler generic-snap "$pkg" "$pkgversion"
        SUBGENERIC='snap'
    elif rhas "$alpkg" "\.flatpak$" ; then
        __epm_pack_run_handler generic-flatpak "$pkg" "$pkgversion" "$pkg_urls_downloaded"
        SUBGENERIC='flatpak'
    else
        __epm_pack_run_handler generic-tar "$pkg" "$pkgversion"
        SUBGENERIC='tar'
    fi

    # Backends consume a single artifact; packrule sets are expanded by
    # __epm_repack_source before reaching this generic conversion path.
    [ -s "$returntarname" ] || fatal 'Can'\''t read result from pack: $returntarname is not a readable file.'

    # a pack.d script from packrules.list can return a tar with yaml metadata: pack it directly, not via alien
    if [ -z "$SUBGENERIC" ] && rhas "$returntarname" "\.(tar|tar\.gz|tar\.bz2|tar\.xz|tgz)$" && [ -r "$returntarname.eepm.yaml" ] ; then
        SUBGENERIC='tar'
    fi

    alpkg=$(basename $returntarname)
    # FIXME: looks like a hack with current dir
    if ! [ "$returntarname" -ef "$alpkg" ] ; then
        cp $verbose $returntarname $alpkg
        [ -r "$returntarname.eepm.yaml" ] && cp $verbose $returntarname.eepm.yaml $alpkg.eepm.yaml
    fi
}



__epm_repack_single()
{
    local pkg="$1"
    local packversion="$2"
    local packrelease="$3"
    case $PKGFORMAT in
        rpm)
            if [ "$BASEDISTRNAME" = "alt" ] ; then
                if epm status --original "$pkg" ; then
                    fatal_warning "Repacking package $pkg from ALT repository is dangerous and forbidden (see https://bugzilla.altlinux.org/56355)."
                fi
                if epm status --repacked "$pkg" ; then
                    fatal_warning "Repacking already repacked package $pkg is uselessly."
                fi
            fi
            __epm_repack_to_rpm "$pkg" "$packversion" "$packrelease" || return
            ;;
        deb)
            # repack via rpm if source is not deb or we have rpm rule for the package
            if __epm_have_repack_rule "$pkg" || ! rhas "$pkg" "\.deb$" ; then
                # we have repack rules only for rpm, so use rpm step in any case
                # save original depends before deb→rpm conversion
                local orig_deb_depends=""
                local orig_pkg_type="$(get_package_type "$pkg")"
                if [ "$orig_pkg_type" = "deb" ] ; then
                    orig_deb_depends="$(epm requires "$pkg" 2>/dev/null)"
                elif [ "$orig_pkg_type" = "rpm" ] ; then
                    # extract non-library package-name Requires from RPM
                    orig_deb_depends="$(epm requires --debian "$pkg" 2>/dev/null)"
                fi
                __epm_repack_to_rpm "$pkg" "$packversion" "$packrelease" || return
                [ -n "$repacked_pkg" ] || return
                __epm_repack_to_deb $repacked_pkg "$orig_deb_depends" "$orig_pkg_type"
            else
                __epm_repack_to_deb "$pkg" || return
            fi
            ;;
        pkg.tar.xz|pkg.tar.zst)
            __epm_repack_to_arch "$pkg" || return
            ;;
        *)
            fatal '$PKGFORMAT is not supported for repack yet'
            ;;
    esac

    return 0
}

__epm_repack_source()
{
    local pkg="$1"
    local packversion="$2"
    local packrelease="$3"
    local source_packages="$pkg"
    local source_dir artifact

    if ! rhas "$pkg" "\.(rpm|deb)$" && __check_packrule "$(basename "$pkg")" ; then
        pkg="$(realpath "$pkg")" || return
        source_dir="$(mktemp -d --tmpdir="$BIGTMPDIR")" || fatal
        remove_on_exit "$source_dir"
        local previous_dir="$PWD"
        cd "$source_dir" || return
        __epm_pack_run_handler "$__PACKRULE" "$pkg" "$packversion" "$pkg_urls_downloaded" '' || {
            cd "$previous_dir" || fatal
            return 1
        }
        source_packages="$returntarname"
        cd "$previous_dir" || return
    fi

    for artifact in $source_packages ; do
        repacked_pkg=''
        __epm_repack_single "$artifact" "$packversion" "$packrelease" || return
        [ -n "$repacked_pkg" ] || return 1
        repacked_pkgs="${repacked_pkgs:+$repacked_pkgs }$repacked_pkg"
    done
}

__epm_repack()
{
    local pkg
    repacked_pkgs=''
    # hyphen is not allowed in rpm version and means revision in deb:
    # numeric build suffix to plus (like -4 -> +4), pre-release suffix to tilde (like -b1 -> ~b1)
    # keep in sync with repack.d/generic.sh
    local packversion="$(echo "${EPM_REPACK_VERSION:-}" | sed -e 's/-\([0-9]\)/+\1/g' -e 's/-/~/g')"
    local packrelease="${EPM_REPACK_RELEASE:-}"
    [ -n "$pkg_urls_downloaded" ] || pkg_urls_downloaded="${EPM_REPACK_URL:-}"

    print_sha256sum $pkg_files

    for pkg in "$@" ; do
        __epm_repack_source "$pkg" "$packversion" "$packrelease" || fatal 'Error with $pkg repacking.'
    done
}


epm_repack_help()
{
    message "epm repack - repack packages to native format"
    message "Usage: epm repack [options] <package files>"
    message ""
    message "Options:"
    message "  --install              install repacked packages"
    message "  --check-repack-rule    warn if there is a repack rule for the package"
}

epm_repack()
{
    local opt
    for opt in $pkg_options ; do
        case "$opt" in
            -h|--help)
                epm_repack_help
                return
                ;;
            --check-repack-rule)
                __epm_check_if_needed_repack $pkg_files
                return
                ;;
        esac
    done

    # if possible, it will put pkg_urls into pkg_files and reconstruct pkg_filenames
    if [ -n "$pkg_urls" ] ; then
        __download_pkg_urls
        pkg_urls=
    fi

    [ -n "$pkg_names" ] && warning 'Can'\''t find $pkg_names files'
    [ -z "$pkg_files" ] && info "Empty repack list was skipped" && return 22
    if __epm_repack $pkg_files && [ -n "$repacked_pkgs" ] ; then
        if [ -n "$install" ] ; then
            [ "$allow_repack_install" = "0" ] && fatal "Installing repacked packages is forbidden by allow_repack_install=0 in $CONFIGDIR/eepm.conf"
            epm install $repacked_pkgs
            return
        fi

        for i in $repacked_pkgs ; do
            [ "$i" -ef "$EPMCURDIR/$(basename "$i")" ] || cp $i "$EPMCURDIR"
        done
        if [ -z "$quiet" ] ; then
            echo
            message "Adapted packages:"
            for i in $repacked_pkgs ; do
                echo "    $EPMCURDIR/$(basename "$i")"
            done
        fi
    fi

}

# File bin/epm-repack-arch:

__epm_update_debtap_db()
{
    local needs_update=0

    if ! ls /var/cache/pkgfile 2> /dev/null | grep -E '*.files?(.[[:digit:]]{3})' > /dev/null 2>&1; then
        needs_update=1
    fi

    if [[ ! $(ls /var/cache/debtap/*-packages-files 2> /dev/null) ]]; then
        needs_update=1
    fi

    if [ $needs_update -eq 1 ]; then
        info "Updating debtap database (cache files are missing)..."
        sudocmd debtap -u || warning "Could not update debtap database"
    fi
}

__epm_repack_to_arch()
{
    local pkg="$1"

    assure_exists debtap

    repacked_pkg=''

    local TDIR
    TDIR="$(mktemp -d --tmpdir=$BIGTMPDIR)" || fatal
    remove_on_exit $TDIR

    umask 022

    abspkg="$(realpath "$pkg")"
    info 'Repacking $abspkg to local Arch format (inside $TDIR) ...'

    alpkg=$(basename $pkg)
    # don't use abs package path: copy package to temp dir and use there
    __epm_repack_copy $abspkg $TDIR/$alpkg

    cd $TDIR || fatal

    __epm_update_debtap_db

    info "Generating package using debtap..."
    docmd debtap -Q $verbose $TDIR/$alpkg

    # Find the generated package file
    local repacked_arch="$(realpath $TDIR/*.pkg.tar.* 2>/dev/null)"
    if [ -s "$repacked_arch" ] ; then
        remove_on_exit "$repacked_arch"
        repacked_pkg="$repacked_arch"
    else
        warning 'Can'\''t find converted arch package for source binary package $pkg (got $repacked_arch)'
    fi

    cd "$EPMCURDIR" >/dev/null

    return 0
}

# File bin/epm-repack-deb:


__need_skip_dh_strip_nondeterminism()
{
    [ -f "$(dirname "$1")/.eepm_skip_deb_dh_strip_nondeterminism" ]
}

__epm_repack_to_deb()
{
    local pkg="$1"
    local orig_deb_depends="$2"
    local orig_pkg_type="$3"

    repacked_pkg=''

    local TDIR
    TDIR="$(mktemp -d --tmpdir=$BIGTMPDIR)" || fatal
    remove_on_exit $TDIR

    umask 022

    # alien uses $EMAIL for Maintainer email (not DEBEMAIL)
    # and always takes the name from system GECOS (can't override without patching alien)
    # TODO: fix Maintainer name in the generated deb (replace GECOS with "EPM")
    export EMAIL="support@eepm.ru"

    if echo "$pkg" | grep -q "\.deb" ; then
        warning "Repack deb to deb is not supported yet."
    fi

        abspkg="$(realpath "$pkg")"
        info 'Repacking $abspkg to local deb format (inside $TDIR) ...'

        alpkg=$(basename $pkg)
        # don't use abs package path: copy package to temp dir and use there
        __epm_repack_copy $abspkg $TDIR/$alpkg

        cd $TDIR || fatal
        __prepare_source_package "$(pwd)/$alpkg"

        # generate debian/ dir without building
        __run_alien "$alpkg" --single -k $scripts

        # find the generated source directory (must contain debian/)
        local debsrcdir
        debsrcdir="$(ls -1d */debian 2>/dev/null | sed 's|/debian$||' | head -n1)"
        [ -n "$debsrcdir" ] && debsrcdir="$debsrcdir/"
        if [ -z "$debsrcdir" ] ; then
            warning 'Can'\''t find alien generated directory for $pkg'
            cd - >/dev/null
            return 1
        fi

        # Some repack scripts need to keep bundled archives byte-identical.
        # The opt-in marker is written by skip_deb_dh_strip_nondeterminism().
        if __need_skip_dh_strip_nondeterminism "$abspkg" ; then
            cat >>"$debsrcdir"debian/rules <<'EOF'

override_dh_strip_nondeterminism:
	@echo "Skipping dh_strip_nondeterminism for this repack"
EOF
        fi

        # inject original depends into debian/control
        if [ -n "$orig_deb_depends" ] ; then
            info "Injecting Depends: $orig_deb_depends"
            if [ "$orig_pkg_type" = "rpm" ] ; then
                # RPM source: add non-lib requires alongside shlibs
                sed -i -e "s|\${shlibs:Depends}|\${shlibs:Depends}, $orig_deb_depends|" "$debsrcdir"debian/control
            else
                # DEB source: replace shlibs placeholder with original depends
                sed -i -e "s|\${shlibs:Depends}|$orig_deb_depends|" "$debsrcdir"debian/control
            fi
        fi

        # build the deb
        ( cd "$debsrcdir" && a= fakeroot debian/rules binary )

        local DEBCONVERTED
        DEBCONVERTED="$(ls -1 *.deb 2>/dev/null | head -n1)"
        if [ -n "$DEBCONVERTED" ] ; then
            repacked_pkg="$repacked_pkg $(realpath $DEBCONVERTED)"
            remove_on_exit "$(realpath $DEBCONVERTED)"
        else
            warning 'Can'\''t find converted deb for source binary package $pkg'
        fi
        cd - >/dev/null

    return 0
}

# File bin/epm-repack-rpm:



has_repack_script()
{
    [ -s "$(get_repack_script "$1")" ]
}

__apply_fix_code()
{
    local repackcode="$(get_repack_script "$1")"
    [ -s "$repackcode" ] || return 0
    [ -f "$repackcode.rpmnew" ] && warning 'There is .rpmnew file(s) in $EPM_REPACK_SCRIPTS_DIR dir. The pack script can be outdated.'

    shift
    [ "$PROGDIR" = "/usr/bin" ] && SCPATH="$PATH" || SCPATH="$PROGDIR:$PATH"
    local bashopt=''
    [ -n "$debug" ] && bashopt='-x'
    showcmd $repackcode "$1" "$2" "$3" "$4" "$5"
    ( unset EPMCURDIR ; export PATH=$SCPATH ; $CMDSHELL $bashopt $repackcode "$1" "$2" "$3" "$4" "$5" ) || fatal 'There is an error from $repackcode script'
}

__create_rpmmacros()
{
    cat <<EOF >$HOME/.rpmmacros
%_topdir    $HOME/RPM
%_tmppath    $TMPDIR

%packager    EPM <support@eepm.ru>
%_vendor    EEPM
%_gpg_name    support@etersoft.ru
%_allow_root_build    1
EOF
    remove_on_exit "$HOME/.rpmmacros"
}

__assure_exists_rpmbuild()
{
    # checking both if they already installed
    RPMBUILD=/usr/bin/eepm-rpmbuild
    if [ -x $RPMBUILD ] ; then
        info "will use eepm-rpmbuild for rpm packing"
        export EPM_RPMBUILD=$RPMBUILD
        return
    fi

    RPMBUILD=/usr/bin/rpmbuild
    [ -x "$RPMBUILD" ] && return


    # try install eepm-rpm-build
    RPMBUILD=/usr/bin/eepm-rpmbuild
    try_assure_exists $RPMBUILD eepm-rpm-build

    if [ -x $RPMBUILD ] ; then
        info "will use eepm-rpmbuild for rpm packing"
        export EPM_RPMBUILD=$RPMBUILD
        return
    fi


    # return to the default
    RPMBUILD=/usr/bin/rpmbuild

    # TODO: check for all systems
    case $PKGFORMAT in
        rpm)
            assure_exists $RPMBUILD rpm-build
            ;;
        deb)
            assure_exists $RPMBUILD rpm
            ;;
    esac
}


__epm_check_repacked_package_req()
{
    local name="$1"
    local grep_flag="$2"
    local alf="$CONFIGDIR/reqstoplist.list"
    [ -s "$alf" ] || return 0
    [ -n "$name" ] || return 0
    local tmpalf=$(__convert_pkgallowscripts_to_regexp "$alf")
    remove_on_exit $tmpalf
    [ -n "$verbose" ] && echo "reqstop rules: $(cat $tmpalf)"
    # feed requires one per line: patterns are anchored (^...$), so a forbidden
    # require must be matched as a whole token, not as part of a space-joined line
    ! echo "$name" | tr ' ' '\n' | grep $grep_flag -f $tmpalf
    local res=$?
    rm $tmpalf
    return $res
}


epm_check_repacked_rpm()
{
    local pkg="$1"
    [ -n "$force" ] && return

    [ -z "$quiet" ] && info 'Checking for forbidden requires of $pkg package ...'
    local req="$(epm --quiet requires "$pkg")"

    # don't check requires marked as epm-forced-req in Provides:
    local forcedreq="$(epm --quiet provides "$pkg" | sed -n 's/^epm-forced-req(\(.*\))$/\1/p')"
    req="$(estrlist exclude "$forcedreq" "$req" | xargs -n 1000 echo)"

    __epm_check_repacked_package_req "$req" -q && return
    warning 'There are forbidden requires in $pkg package:'
    __epm_check_repacked_package_req "$req"
    fatal "Unnecessary dependencies appear due to incorrect packaging. Check the repack rule."
}




__epm_repack_to_rpm()
{
    local pkg="$1"
    local packversion="$2"
    local packrelease="$3"

    # will set RPMBUILD
    __assure_exists_rpmbuild

    umask 022

    # TODO: improve
    if echo "$pkg" | grep -q "\.deb" ; then
        assure_exists dpkg
        # TODO: Для установки требует: /usr/share/debconf/confmodule но пакет не может быть установлен
        # assure_exists debconf
    fi

    local alpkg
    local abspkg
    local tmpbuilddir

    repacked_pkg=''

        # TODO: keep home?
        HOME="$(mktemp -d --tmpdir=$BIGTMPDIR)" || fatal
        unset BASH_ENV
        remove_on_exit $HOME
        export HOME
        __create_rpmmacros

        tmpbuilddir=$HOME/tmp-$(basename $pkg).tmpdir
        mkdir $tmpbuilddir
        abspkg="$(realpath $pkg)"
        info
        info 'Repacking $abspkg to local rpm format (inside $tmpbuilddir) ...'

        alpkg=$(basename $pkg)
        # don't use abs package path: copy package to temp dir and use there
        __epm_repack_copy $abspkg $tmpbuilddir/../$alpkg
        [ -r "$pkg.eepm.yaml" ] && cp $verbose $pkg.eepm.yaml $tmpbuilddir/../$alpkg.eepm.yaml

        cd $tmpbuilddir/../ || fatal
        # fill alpkg and SUBGENERIC
        __prepare_source_package "$(pwd)/$alpkg" "$packversion"
        # override abspkg
        abspkg="$(realpath $alpkg)"
        cd $tmpbuilddir/ || fatal

        local buildroot spec pkgname

        if [ -n "$SUBGENERIC" ] && [ -z "$EPM_USE_ALIEN" ] ; then
            # for tar/appimage/snap: generate spec directly without alien
            __fill_yaml_from_tarball "../$alpkg.eepm.yaml" "../$alpkg"
            __generate_spec_by_yaml "../$alpkg.eepm.yaml" "$tmpbuilddir"
            __unpack_files_from_tarball "../$alpkg.eepm.yaml" "../$alpkg" "$tmpbuilddir"
            local name version
            __set_name_version_by_yaml "../$alpkg.eepm.yaml"
            pkgname="$name"
            spec="$tmpbuilddir/$name.spec"
            buildroot="$tmpbuilddir/$name-$version"
        else
            # for deb/rpm: use alien
            __run_alien --fakeroot "../$alpkg" --generate --to-rpm --keep-version $scripts || fatal

            # remove all empty dirs (hack against broken dpkg with LF in the end of line) (hack for linux_pantum.deb)
            rmdir * 2>/dev/null

            local subdir="$(echo *)"
            [ -d "$subdir" ] || fatal "can't find subdir in" $(pwd)

            buildroot="$tmpbuilddir/$subdir"

            # detect spec and move to tmpbuilddir
            spec="$(echo $buildroot/*.spec)"
            [ -s "$spec" ] || fatal "Can't find spec $spec"
            mv $spec $tmpbuilddir || fatal
            spec="$tmpbuilddir/$(basename "$spec")"

            pkgname="$(grep "^Name: " $spec | sed -e "s|Name: ||g" | head -n1)"
        fi

        # run generic scripts and repack script for the pkg
        cd $buildroot || fatal

        local repackscript="$(resolve_repack_script "$pkgname")"

        __apply_fix_code "generic"             $buildroot $spec $pkgname $abspkg $SUBGENERIC
        __apply_fix_code "generic-$SUBGENERIC" $buildroot $spec $pkgname $abspkg
        __apply_fix_code $repackscript         $buildroot $spec $pkgname $abspkg
        if ! has_repack_script $repackscript ; then
            __apply_fix_code "generic-default" $buildroot $spec $pkgname $abspkg
        fi
        __apply_fix_code "generic-post"        $buildroot $spec $pkgname $abspkg
        cd - >/dev/null

        # reassign package name (could be renamed in fix scripts)
        pkgname="$(grep "^Name: " $spec | sed -e "s|Name: ||g" | head -n1)"

        if [ -n "$packversion" ]; then
            sed -i "s|^Version: .*|Version: $packversion|" "$spec"
        fi
        if [ -n "$packrelease" ]; then
            sed -i "s|^Release: .*|Release: $packrelease|" "$spec"
        fi

        if [ -n "$EEPM_INTERNAL_PKGNAME" ] && [ -z "$force" ]; then
            if ! estrlist contains "$pkgname" "$EEPM_INTERNAL_PKGNAME" ; then
                fatal 'Some bug: the name of the repacking package ($pkgname) differs with the package name ($EEPM_INTERNAL_PKGNAME) from play.d script.'
            fi
        fi

        TARGETARCH=$(epm print info -a | sed -e 's|^x86$|i586|')
        # alien does not preserve BuildArch: noarch in generated spec,
        # so check the original package and restore it
        if rhas "$alpkg" "\.noarch\." && ! grep -q "^BuildArch:.*noarch" "$spec" ; then
            sed -i "s|^Group:.*|&\nBuildArch: noarch|" "$spec"
        fi

        # check that buildroot has actual files (not just empty directories)
        if [ -z "$(find $buildroot -not -type d -print -quit 2>/dev/null)" ] ; then
            fatal 'Buildroot $buildroot contains only empty directories. Package content was lost during repack.'
        fi

        showcmd $RPMBUILD --buildroot $buildroot --target $TARGETARCH -bb $spec
        if [ -n "$verbose" ] ; then
            a='' $RPMBUILD --buildroot $buildroot --target $TARGETARCH -bb $spec || fatal
        else
            a='' $RPMBUILD --buildroot $buildroot --target $TARGETARCH -bb $spec >/dev/null || fatal
        fi

        # remove copy of source binary package (don't mix with generated)
        rm -f $tmpbuilddir/../$alpkg
        local repacked_rpm="$(realpath $tmpbuilddir/../*.rpm)"
        if [ -s "$repacked_rpm" ] ; then
            remove_on_exit "$repacked_rpm"
            repacked_pkg="$repacked_rpm"
        else
            fatal 'Can'\''t find converted rpm for source binary package $pkg (got $repacked_rpm)'
        fi

        # check forbidden requires only if specific repack script exists
        has_repack_script $repackscript && epm_check_repacked_rpm "$repacked_pkg"

        cd "$EPMCURDIR" || fatal "Can't return to the working directory '$EPMCURDIR'"

    true
}


# File bin/epm-repo:


epm_repo_help()
{
    message 'epm repo - manage package repositories
Usage: epm repo [command] [options]
'
    get_help HELPCMD $SHAREDIR/epm-repo
    message '

Examples:
  epm repo set p9          - clean all sources and add default repo for p9 branch
  epm repo set c10f1       - clean all sources and add default repo for c10f1 branch
  epm repo switch p10      - change only branch name to p10
  epm repo add autoimports - add autoimports (from Fedora) repo
  epm repo change yandex   - change only base url part to mirror.yandex.ru server (use epm repo change --list to get possible targets)
  epm repo list            - list current repos

Environment:
  EPM_APT_SOURCES_LIST     - use specified file instead of /etc/apt/sources.list (skip sources.list.d)
  EPM_APT_SOURCES_ROOT     - use specified root directory for /etc/apt/sources.list and sources.list.d
'
}

if_valid_reponame()
{
    [ -n "$1" ] || return 1
    case "$1" in
    -*)
        return 1
        ;;
    esac
    return 0
}

epm_repo()
{
    local CMD="$1"
    [ -n "$CMD" ] && shift
    # Match the exact channel in sources.list or its installed dnf file.
    case "$BASEDISTRNAME:$CMD" in
        alt:enable|alt:disable|alt:remove|alt:rm|alt:del|alt:list)
            local dir
            if [ "$#" -eq 1 ] && dir="$(__alt_deferred_dir "$1")" ; then
                if [ "$PMTYPE" = apt-rpm ] || __alt_dnf_uses_apt_sources ; then
                    set -- "Etersoft/Sisyphus/$dir/"
                elif [ "$CMD" != list ] ; then
                    set -- "$(__alt_deferred_dnf_id "$dir")"
                fi
            fi
            ;;
    esac
    case $CMD in
    "-h"|"--help"|help)               # HELPCMD: help
        epm_repo_help
        ;;
    ""|list)                          # HELPCMD: list enabled repositories (-a|--all for list disabled repositorires too)
        epm_repolist "$@"
        ;;
    change)                           # HELPCMD: <mirror>: switch sources to the mirror (supports etersoft/yandex/basealt/datacenter/truenetwork/msu/altlinux.org/eterfund.org): rewrite URLs to the specified server
        epm_repochange "$@"
        ;;
    set)                              # HELPCMD: <repo>: remove all existing sources and add default mirror for the branch
        if_valid_reponame "$1" || fatal "No valid repository is specified."
        [ -n "$quiet" ] || epm repo list
        local repo="$*"
        confirm_info 'You are about to set repo $repo (all repos will be removed).'
        # Remember current mirror before removing repos
        local current_mirror
        # dnf repos are available only on one mirror
        { [ "$PMTYPE" = "apt-rpm" ] || __alt_dnf_supports_aptrpm ; } && current_mirror=$(__get_current_mirror)
        # keep the type of dnf repos (apt-rpm or rpm-md) for the recreated repos
        __alt_dnf_uses_aptrpm_repos && export EPM_DNF_REPO_TYPE="apt-rpm"
        try_change_alt_repo
        # install a downloader while the current repos are still available
        [ "$BASEDISTRNAME" = "alt" ] && [ "$PMTYPE" != "apt-rpm" ] && __alt_assure_downloader
        epm repo rm all
        epm addrepo "$@" || fatal 'Cannot add repo "'$@'", restoring...'
        # Restore mirror if it was detected
        if [ -n "$current_mirror" ] ; then
            epm repo change "$current_mirror" || warning "Failed to restore mirror $current_mirror"
        fi
        end_change_alt_repo
        ;;
    switch)                           # HELPCMD: switch repo to <repo>: rewrite URLs to the repo (but use epm release-upgrade [Sisyphus|p10] for upgrade to a next branch)
        epm_reposwitch "$@"
        ;;
    enable)                           # HELPCMD: enable <repo>
        epm_repoenable "$@"
        ;;
    disable)                          # HELPCMD: disable <repo>
        epm_repodisable "$@"
        ;;
    addkey)                           # HELPCMD: add repository gpg key (by URL or file) (run with --help to detail)
        epm_addkey "$@"
        ;;
    importgpg)                        # HELPCMD: import gpg key (by URL or file)
        epm_importgpg "$@"
        ;;
    clean)                            # HELPCMD: remove temp. repos (tasks and CD-ROMs)
        epm_repoclean "$@"
        ;;
    save)                             # HELPCMD: save sources lists to a temp place
        epm_reposave "$@"
        ;;
    restore)                          # HELPCMD: restore sources lists from a temp place
        epm_reporestore "$@"
        ;;
    reset)                            # HELPCMD: reset repo lists to the distro default
        epm_reporeset "$@"
        ;;
    status)                           # HELPCMD: print repo status
        epm_repostatus "$@"
        ;;
    add)                              # HELPCMD: add package repo (etersoft, autoimports, --disabled); run with param to get list
        epm_addrepo "$@"
        ;;
    Add)                              # HELPCMD: like add, but do update after add
        epm_addrepo "$@"
        epm update
        ;;
    rm|del|remove)                     # HELPCMD: remove repository from the sources lists (epm repo remove all for all)
        epm_removerepo "$@"
        ;;
    fix)                              # HELPCMD: fix paths in sources lists (ALT Linux only)
        epm_repofix "$@"
        ;;
    mirrors)                          # HELPCMD: list and test ALT Linux mirrors (run with --help for subcommands)
        epm_repomirrors "$@"
        ;;

    create)                            # HELPCMD: create (initialize) repo: [path] [name]
        epm_repocreate "$@"
        ;;
    index)                            # HELPCMD: index repo (update indexes): [--init] [path] [name]
        epm_repoindex "$@"
        ;;
    pkgadd)                           # HELPCMD: add to <dir> applied <package-filename|task> [...]
        epm_repo_pkgadd "$@"
        ;;
    pkgupdate)                        # HELPCMD: replace in <dir> with new <package-filename|task> [...]
        epm_repo_pkgupdate "$@"
        ;;
    pkgdel)                           # HELPCMD: del from <dir> <package1> [<package2>...]
        epm_repo_pkgdel "$@"
        ;;
    *)
        fatal 'Unknown command $ epm repo $CMD'
        ;;
esac

}

# File bin/epm-repo-addkey:



__epm_get_file_from_url()
{
    local url="$1"
    local tmpfile
    tmpfile=$(mktemp -u) || fatal
    remove_on_exit $tmpfile
    eget -O "$tmpfile" "$url" >/dev/null
    echo "$tmpfile"
}

__epm_altgpg()
{
    sudocmd gpg --no-default-keyring --keyring /usr/lib/alt-gpgkeys/pubring.gpg "$@"
}

__epm_importgpg_altlinux()
{
    local res
    local url="$1"
    local tmpfile=$(__epm_get_file_from_url "$url") || fatal
    # just always try import
    __epm_altgpg --import $tmpfile
    res=$?
    rm $tmpfile
    return $res
}


__epm_altgpg_get_fingerprint()
{
    __epm_altgpg --with-colons --with-fingerprint "$1" | grep fpr | rev | cut -d":" -f2 | rev
}

__epm_altgpg_get_comment()
{
    __epm_altgpg --with-colons --with-fingerprint "$1" | grep pub | rev | cut -d":" -f2 | rev
}

__epm_addkey_altlinux()
{
    local name
    local url="$1"
    shift
    if is_url "$url" ; then
        name="$(basename "$url" .gpg)"
    else
        name="$url"
        url="$1"
        shift
    fi

    local fingerprint
    if is_url "$url" ; then
        fingerprint="$1"
        shift
    else
        fingerprint="$url"
        url=""
    fi

    local comment="$1"
    # compat
    [ -n "$2" ] && name="$2"

    local tmpfile=''

    if [ -n "$url" ] ; then
        tmpfile=$(__epm_get_file_from_url "$url") || fatal
        [ -s "$tmpfile" ] || fatal 'Can'\''t download $url'
        # /usr/lib/alt-gpgkeys belongs to alt-gpgkeys package and is replaced on its update,
        # apt-gpgkeys-pki merges it with the keys from /etc/pki/apt-gpg/sources (APT::GPG::Homedir)
        epm install --skip-installed apt-gpgkeys-pki
        if [ -x /usr/bin/apt-gpgkeys ] ; then
            sudocmd mkdir -p /etc/pki/apt-gpg/sources
            sudocmd cp $tmpfile /etc/pki/apt-gpg/sources/$name.gpg || fatal
            sudocmd chmod 644 /etc/pki/apt-gpg/sources/$name.gpg
            sudocmd /usr/bin/apt-gpgkeys update || fatal
        else
            warning 'apt-gpgkeys-pki is not installed, the key is imported to /usr/lib/alt-gpgkeys and will be lost on alt-gpgkeys update'
            __epm_altgpg --import $tmpfile
        fi
    fi

    if [ ! -s /etc/apt/vendors.list.d/$name.list ] ; then

        if [ -z "$fingerprint" ] || [ -z "$comment" ] ; then
            [ -n "$url" ] || fatal "can't get fingerprint and comment from url, missed url"
            [ -n "$tmpfile" ] || tmpfile=$(__epm_get_file_from_url "$url") || fatal
            fingerprint="$(__epm_altgpg_get_fingerprint "$tmpfile")"
            comment="$(__epm_altgpg_get_comment "$tmpfile")"
        fi

        [ -n "$fingerprint" ] || fatal "missed fingerprint"
        [ -n "$comment" ] || fatal "missed comment"

        cat << EOF | sudorun tee /etc/apt/vendors.list.d/$name.list
simple-key "$name" {
        FingerPrint "$fingerprint";
        Name "$comment";
}
EOF
    fi

}


__epm_dearmor_to_armor()
{
    local file="$1"
    grep -q -- "-----BEGIN PGP PUBLIC KEY BLOCK-----" "$file" && return
    assure_exists gpg gnupg2
    local tmpdir
    tmpdir=$(mktemp -d) || fatal
    remove_on_exit $tmpdir
    a='' gpg --homedir $tmpdir --quiet --import "$file" 2>/dev/null || fatal 'Can'\''t import key from $file'
    a='' gpg --homedir $tmpdir --export --armor >"$file" 2>/dev/null || fatal
}

__epm_addkey_alt_dnf()
{
    local name
    local url="$1"
    shift
    if is_url "$url" ; then
        name="$(basename "$url" | sed -e 's/\.\(gpg\|asc\|key\)$//')"
    else
        name="$url"
        url="$1"
        shift
    fi
    # compat
    [ -n "$3" ] && name="$3"

    is_url "$url" || { warning 'Skipping key $name: there is no key URL' ; return 0 ; }

    local target="/etc/pki/rpm-gpg/RPM-GPG-KEY-$name"
    local tmpfile
    tmpfile=$(__epm_get_file_from_url "$url") || fatal
    [ -s "$tmpfile" ] || fatal 'Can'\''t download $url'
    __epm_dearmor_to_armor $tmpfile
    chmod 644 $tmpfile
    sudocmd mkdir -p /etc/pki/rpm-gpg
    sudocmd cp $tmpfile "$target"
    sudocmd rpm --import "$target"
}

__epm_addkey_alpine()
{
    local name
    local url="$1"
    shift
    if is_url "$url" ; then
        name="$(basename "$url" .rsa)"
    else
        name="$url"
        url="$1"
        shift
    fi

    local target="/etc/apk/keys/$name.rsa"

    [ -s $target ] && return

    local tmpfile=$(__epm_get_file_from_url $url) || fatal
    sudocmd cp $tmpfile $target
}


__epm_addkey_dnf()
{
    local name
    local url="$1"
    shift
    if is_url "$url" ; then
        name="$(basename "$url" .gpg)"
    else
        name="$url"
        url="$1"
        shift
    fi
    local gpgkeyurl="$1"
    local nametext="$2"
    # compat
    [ -n "$3" ] && name="$3"

    # TODO: missed name, nametext, gpgkeyurl (disable gpgcheck=1)

    local target="/etc/yum.repos.d/$name.repo"
    [ -s $target ] && return

    local tmpfile
    tmpfile=$(mktemp) || fatal
    remove_on_exit $tmpfile
    cat >$tmpfile <<EOF
[$name]
name=$nametext
baseurl=$url
gpgcheck=1
enabled=1
gpgkey=$gpgkeyurl
EOF
    #epm repo add $tmpfile
    chmod 644 $tmpfile
    sudocmd cp $tmpfile $target
}


__epm_addkey_deb()
{
    local name
    local url="$1"
    shift
    if is_url "$url" ; then
        name="$(basename "$url" .gpg)"
    else
        name="$url"
        url="$1"
        shift
    fi
    local fingerprint="$1"
    local comment="$2"
    # compat
    [ -n "$3" ] && name="$3"

    # FIXME: check by GPG PUBKEY
    [ -s /etc/apt/trusted.gpg.d/$name.gpg ] && return

    if [ -z "$fingerprint" ] ; then
        local tmpfile
        tmpfile=$(__epm_get_file_from_url $url) || fatal
        if head -n3 $tmpfile | grep -q -- "-----BEGIN PGP PUBLIC KEY BLOCK-----" ; then
            # This is a GnuPG extension to OpenPGP
            assure_exists gpg gnupg
            remove_on_exit $tmpfile.gpg
            a= gpg --dearmor <$tmpfile >$tmpfile.gpg || fatal
            tmpfile=$tmpfile.gpg
        fi
        # put the key where [signed-by=/etc/apt/trusted.gpg.d/$name.gpg] expects it (apt-key is deprecated)
        sudocmd install -m 0644 $tmpfile /etc/apt/trusted.gpg.d/$name.gpg
        return
    fi
    sudocmd apt-key adv --keyserver "$url" --recv "$fingerprint"
}

epm_importgpg()
{

if [ "$1" = "-h" ] || [ "$1" = "--help" ] || [ -z "$1" ] ; then
    message "Usage: $ epm repo importgpg <url>"
    return
fi

remove_on_exit

case $BASEDISTRNAME in
    "alt")
        if [ "$PMTYPE" = "dnf-rpm" ] || [ "$PMTYPE" = "dnf5-rpm" ] ; then
            local tmpfile
            tmpfile=$(__epm_get_file_from_url "$1") || fatal
            __epm_dearmor_to_armor $tmpfile
            sudocmd rpm --import $tmpfile
            return
        fi
        __epm_importgpg_altlinux "$@"
        return
        ;;
esac

}




epm_addkey()
{

if [ "$1" = "-h" ] || [ "$1" = "--help" ] || [ -z "$1" ] ; then
    message "Usage: $ epm repo addkey [name] [url] [fingerprint/gpgkey] [comment/name]"
    return
fi

remove_on_exit

case $BASEDISTRNAME in
    "alt")
        # APT-RPM repos of dnf check signatures by the vendor keys from vendors.list (as apt does)
        if [ "$PMTYPE" = "dnf-rpm" ] || [ "$PMTYPE" = "dnf5-rpm" ] && ! __alt_dnf_supports_aptrpm ; then
            __epm_addkey_alt_dnf "$@"
            return
        fi
        __epm_addkey_altlinux "$@"
        return
        ;;
    "alpine")
        __epm_addkey_alpine "$@"
        return
        ;;
esac

case $PMTYPE in
    apt-dpkg)
        __epm_addkey_deb "$@"
        ;;
    dnf-*|dnf5-*|yum-*)
        __epm_addkey_dnf "$@"
        ;;
esac

}



# File bin/epm-repochange:


__url_to_sed_pattern()
{
    echo "$1" | sed -e 's|^https:||' -e 's|/\([^/]*\)$|\\([/ ]\\)\1|'
}

__subst_with_repo_url()
{
    __load_alt_mirror_db
    local input="$1"
    local new_pattern="$2"

    local name url pattern
    while read -r name url ; do
        [ -z "$name" ] && continue
        pattern=$(__url_to_sed_pattern "$url")
        input=$(echo "$input" | sed -e "s|$pattern|$new_pattern|")
    done <<EOF
$__ALT_MIRROR_DB
EOF
    echo "$input"
}


__change_repo_lines()
{
    local REPLTO="$1"
    local NN
    grep -v "file:/" | while read nn ; do
        NN="$(__subst_with_repo_url "$nn" "$REPLTO")"
        [ "$NN" = "$nn" ] && continue
        epm addrepo "$NN" && epm removerepo "$nn" || return 1
    done
}

__change_repo_dnf()
{
    local REPLTO="$1"
    local type url newurl

    # rpm-md metadata is not available on all mirrors: check before changing anything
    __get_alt_dnf_repos | while read -r type url ; do
        [ "$type" = "rpm-md" ] || continue
        newurl="$(__subst_with_repo_url "$url" "$REPLTO")"
        [ "$newurl" = "$url" ] && continue
        eget --check-url "$newurl/repodata/repomd.xml" && continue
        warning 'There is no rpm-md metadata at $newurl'
        return 1
    done || return

    local f line newline tmpfile
    for f in "$(__get_yum_repos_dir)"/*.repo ; do
        [ -r "$f" ] || continue
        grep -q "^[[:space:]]*baseurl[[:space:]]*=" "$f" || continue
        tmpfile=$(mktemp) || fatal
        remove_on_exit $tmpfile
        while IFS= read -r line ; do
            case "$line" in
                baseurl*|[[:space:]]*baseurl*)
                    newline="$(__subst_with_repo_url "$line" "$REPLTO")"
                    ;;
                *)
                    newline="$line"
                    ;;
            esac
            printf "%s\n" "$newline"
        done < "$f" > $tmpfile
        cmp -s "$f" $tmpfile && continue
        chmod 644 $tmpfile
        sudocmd cp $tmpfile "$f" || return
    done
}

__change_repo()
{
    local REPLTO="$1"
    case $PMTYPE in
        dnf-rpm|dnf5-rpm)
            __change_repo_dnf "$REPLTO" || return
            # dnf5 takes repos from sources.list (libdnf5-plugin-apt)
            __alt_dnf_uses_apt_sources || return 0
            ( quiet=1 ; print_apt_sources_list ) | __change_repo_lines "$REPLTO"
            ;;
        *)
            epm --quiet repo list | __change_repo_lines "$REPLTO"
            ;;
    esac
}


__epm_repochange_alt()
{
    local current_mirror mirror
    current_mirror=$(__get_current_mirror)
    mirror="$1"

    case "$mirror" in
        "--list")
            __list_mirrors "$current_mirror" "$short"
            ;;
        *)
            local pattern
            pattern="$(__alt_mirror_change_pattern "$mirror")"
            if [ -n "$pattern" ] ; then
                __change_repo "$pattern"
            else
                fatal 'Unsupported mirror: $mirror. Use --list to see available mirrors.'
            fi
            ;;
    esac
}


epm_repochange()
{
    [ "$1" = "--help" ] && message "Use --list to get all possible targets" && return
    if [ "$1" != "--list" ] ; then
        epm_repofix
    fi
    case $BASEDISTRNAME in
        "alt")
            __epm_repochange_alt "$@"
            ;;
         *)
            fatal 'Repo change Unsupported for $BASEDISTRNAME'
            ;;
    esac
}

# File bin/epm-repodisable:



__epm_repodisable_alt()
{
    __assure_root_for_apt_sources
    case "$1" in
        --regex|--regexp)
            regexp="--regexp"
            shift
            ;;
    esac
    local rl
    # ^rpm means full string
    if rhas "$1" "\^rpm" ; then
        rl="$(echo "$1" | sed -e 's|\^||')"
    else
        rl="$(epm --quiet $regexp repo list "$@")"
        [ -z "$rl" ] && warning 'Can'\''t find $* entries in the repos (see epm repolist output)' && return 1
    fi
    local apt_lists
    apt_lists="$(filter_glob_list $APT_ALL_SOURCES_LIST)"
    [ -z "$apt_lists" ] && return 0
    echo "$rl" | while read rp ; do
        [ -n "$dryrun" ] && message 'will comment $rp' && continue
        sed -i -e "s|^\($(sed_escape "$rp")\)|#\1|" $apt_lists
    done
}


epm_repodisable()
{

case $PMTYPE in
    apt-rpm|apm-rpm)
        __epm_repodisable_alt "$@"
        ;;
    apt-dpkg|aptitude-dpkg)
        local files
        files="$(__find_deb822_files_by_pattern "$1")"
        if [ -n "$files" ] ; then
            __assure_root_for_apt_sources
            echo "$files" | while read f ; do
                info "Disabling $f ..."
                __deb822_disable "$f"
            done
        else
            __epm_repodisable_alt "$@"
        fi
        ;;
    yum-rpm)
        docmd yum repolist $verbose
        [ -n "$verbose" ] || info "Use --verbose if you need detail information."
        ;;
    dnf-rpm|dnf5-rpm)
        if __alt_dnf_uses_apt_sources ; then
            __epm_repodisable_alt "$@"
            return
        fi
        __epm_dnf_set_repo_enabled 0 "$@"
        ;;
    pisi)
        docmd pisi disable-repo "$@"
        ;;
    eoget)
        docmd eoget disable-repo "$@"
        ;;
    *)
        fatal 'Have no suitable command for $PMTYPE in epm_repodisable()'
        ;;
esac

}

# File bin/epm-repoenable:



__epm_repoenable_alt()
{
    __assure_root_for_apt_sources
    local rl
    # ^rpm means full string
    if rhas "$1" "\^rpm" ; then
        rl="$(echo "$1" | sed -e 's|\^||')"
        # check if this line exists as a comment (tolerant to / vs space in paths)
        if ! grep -q -E "^[[:space:]]*#[[:space:]]*$(sed_escape_relaxed "$rl")" $APT_ALL_SOURCES_LIST 2>/dev/null ; then
            return 1
        fi
    else
        rl="$( epm --quiet repolist --all 2>/dev/null | grep -F "$1" | sed -e 's|[[:space:]]*#[[:space:]]*||' )"
        [ -z "$rl" ] && warning 'Can'\''t find commented $1 in the repos (see # epm repolist output)' && return 1
    fi
    local apt_lists
    apt_lists="$(filter_glob_list $APT_ALL_SOURCES_LIST)"
    [ -z "$apt_lists" ] && return 0
    echo "$rl" | while read rp ; do
        [ -n "$dryrun" ] && message 'will uncomment $rp' && continue
        sed -i -e "s|^[[:space:]]*#[[:space:]]*\($(sed_escape_relaxed "$rp")\)|\1|" $apt_lists
    done
}


epm_repoenable()
{

case $PMTYPE in
    apt-rpm|apm-rpm)
        __epm_repoenable_alt "$@"
        ;;
    apt-dpkg|aptitude-dpkg)
        local files
        files="$(__find_deb822_files_by_pattern "$1")"
        if [ -n "$files" ] ; then
            __assure_root_for_apt_sources
            echo "$files" | while read f ; do
                info "Enabling $f ..."
                __deb822_enable "$f"
            done
        else
            __epm_repoenable_alt "$@"
        fi
        ;;
    yum-rpm)
        docmd yum repolist $verbose
        [ -n "$verbose" ] || info "Use --verbose if you need detail information."
        ;;
    dnf-rpm|dnf5-rpm)
        if __alt_dnf_uses_apt_sources ; then
            __epm_repoenable_alt "$@"
            return
        fi
        __epm_dnf_set_repo_enabled 1 "$@"
        ;;
    eoget)
        docmd eoget enable-repo "$@"
        ;;
    pisi)
        docmd pisi enable-repo "$@"
        ;;
    *)
        fatal 'Have no suitable command for $PMTYPE in epm_repoenable()'
        ;;
esac

}

# File bin/epm-repofix:



__replace_text_in_alt_repo()
{
    local i
    for i in $APT_ALL_SOURCES_LIST ; do
        [ -s "$i" ] || continue
        # TODO: don't change file if untouched
        #grep -q -- "$1" "$i" || continue
        regexp_subst "/^[[:blank:]]*#/! { $1; }" "$i"
    done
}

__repofix_check_vendor()
{
    local i
    for i in /etc/apt/vendors.list.d/*.list; do
        [ -e "$i" ] || continue
        grep -q "^simple-key \"$1\"" $i && return
    done
    return 1
}

__repofix_filter_vendor()
{
    local br="$1"
    br="$(echo "$br" | sed -e "s|\..*||")"
    case $br in
        c8*)
            br="cert8"
            ;;
        c9*)
            br="cert8"
            ;;
        c10*)
            br="cert8"
            ;;
        Sisyphus)
            br="alt"
            ;;
    esac
    echo "$br"
}


__replace_alt_version_in_repo()
{
    local i
    #echo "Upgrading $DISTRNAME from $1 to $2 ..."
    epm --quiet repo list | sed -E -e "s|($1)|{\1}->{$2}|g" | grep -E --color -- "$1"
    # ask and replace only we will have changes
    if epm --quiet repo list | grep -E -q -- "$1" ; then
        __replace_text_in_alt_repo "s!$1!$2!g"
    fi
}

__alt_replace_sign_name()
{
    local TO="$1"
    __replace_text_in_alt_repo "s!\[alt\]!$TO!g"
    __replace_text_in_alt_repo "s!\[sisyphus\]!$TO!g"
    __replace_text_in_alt_repo "s!\[updates\]!$TO!g"
    __replace_text_in_alt_repo "s!\[cert[789]\]!$TO!g"
    __replace_text_in_alt_repo "s!\[[tcp][1-3]?[0-9][.f]?[0-9]?\]!$TO!g"
}

__alt_repofix()
{
    local TO="$1"
    epm --quiet repo fix >/dev/null
    if [ -n "$TO" ] ; then
        # TODO: switch it in repo code
        TO="$(__repofix_filter_vendor "$TO")"
        __alt_replace_sign_name "[$TO]"
    fi
}

__alt_branch_reg='[tcp][1-3]?[0-9][.f]?[0-9]?'

epm_reposwitch()
{
    local TO="$1" deferred=''
    [ -n "$TO" ] || fatal "run repo switch with arg (p9, p10, Sisyphus, deferred, deferred-testing, deferred-unstable)"

    case "$TO" in
        --help)
            message "Run with --list to get all possible targets"
            return
            ;;
        --list)
            [ -z "$quiet" ] && message "Possible repo switch targets:"
            echo "p8 p9 p10 p11 c8 c9 c10f1 c10f2 deferred deferred-testing deferred-unstable Sisyphus"
            return
            ;;
        -*)
            fatal 'Unknown option $TO'
            ;;
        sisyphus|Sisyphus)
            TO=Sisyphus
            ;;
        deferred|Deferred|deferred-*|Deferred-BETA)
            [ "$TO" != Deferred-BETA ] || TO=deferred-beta
            deferred="$(__alt_deferred_dir "$TO")" || fatal 'Unknown Deferred channel: $TO'
            ;;
        *)
            echo "$TO" | grep -q -E "^${__alt_branch_reg}$" || fatal 'Unsupported target form $TO. Use --list to get all targets.'
            ;;
    esac

    assure_root

    __alt_dnf_uses_apt_sources || case $PMTYPE in
        dnf-rpm|dnf5-rpm)
            if [ -n "$deferred" ] && [ "$DISTRVERSION" != "Sisyphus" ] ; then
                fatal "Etersoft Sisyphus Deferred supported only for ALT Sisyphus based systems."
            fi
            __epm_reposwitch_alt_dnf "$TO"
            return
            ;;
    esac

    if [ -n "$deferred" ] ; then
        # repo change matches and removes the old mirror using single spaces.
        __replace_text_in_alt_repo "/^rpm[[:blank:]].*(Sisyphus|$__alt_branch_reg\/branch)\// s![[:blank:]]+! !g"
        # Deferred is available on Etersoft mirrors, not on arbitrary ALT mirrors.
        epm --quiet repo change etersoft || fatal "Can't switch to the Etersoft mirror"
        TO=Sisyphus
    fi

    # Etersoft can be part of either the base URL or the distribution path.
    __replace_text_in_alt_repo "s![/[:blank:]]Etersoft[/[:blank:]]+Sisyphus/Deferred(_BETA|_DEVEL)?/! ALTLinux/Sisyphus/!g"

    if [ "$TO" = "Sisyphus" ] ; then
        __replace_alt_version_in_repo "$__alt_branch_reg/branch/" "$TO/"
        if [ -n "$deferred" ] ; then
            __replace_text_in_alt_repo "s![/[:blank:]]ALTLinux[/[:blank:]]+Sisyphus/! Etersoft/Sisyphus/$deferred/!g"
        fi
    else
        __replace_alt_version_in_repo "Sisyphus/" "$TO/branch/"
        __replace_alt_version_in_repo "$__alt_branch_reg/branch/" "$TO/branch/"
    fi

    __alt_repofix "$TO"

    __alt_set_priority_distbranch "$TO"
    #epm repo list
}

__alt_set_priority_distbranch()
{
    local TO="$1"
    case $TO in
        "p10"|"p11"|"Sisyphus"|"Deferred"|deferred|deferred-*)
            rm -fv /etc/rpm/macros.d/{p10,p11}

            [ "$TO" = "p10" ] || [ "$TO" = "p11" ] || TO="sisyphus"

            echo "%_priority_distbranch $TO" >/etc/rpm/macros.d/priority_distbranch
            ;;
        *)
            rm -fv /etc/rpm/macros.d/{p10,p11,priority_distbranch}
            ;;
    esac
}

__epm_reposwitch_alt_dnf()
{
    local TO="$1"
    # keep the type of repos (apt-rpm or rpm-md) for the recreated repos
    export EPM_DNF_REPO_TYPE="$(__alt_dnf_repo_type)"
    # keep the mirror of APT-RPM repos
    [ "$EPM_DNF_REPO_TYPE" = "apt-rpm" ] && export EPM_DNF_APTRPM_MIRROR="$(__alt_dnf_aptrpm_mirror)"
    try_change_alt_repo
    local f
    for f in "$(__get_yum_repos_dir)"/alt-*.repo ; do
        case "$(basename "$f" .repo)" in
            alt-sisyphus|alt-p[0-9]*|alt-c[0-9]*|alt-deferred|alt-deferred-beta|alt-deferred-devel)
                rm -f $verbose "$f"
                ;;
        esac
    done
    epm repo add "$(echo "$TO" | tr "[:upper:]" "[:lower:]")" || fatal 'Can'\''t switch repo to $TO'
    end_change_alt_repo
    __alt_set_priority_distbranch "$TO"
}


__try_fix_apt_source_list()
{
    local list="$1"
    local br="$(__repofix_filter_vendor "$2")"
    local path="$3"
    # FIXME: masked grep: предупреждение: stray \ before /
    if grep -q -e "^[^#].*$path" $list 2>/dev/null ; then
        if __repofix_check_vendor $br ; then
            regexp_subst "/$path/s/^rpm[[:space:]]*([fhr])/rpm [$br] \1/" $list
        else
            warning "Skip set $br vendor key (it is missed) for $list"
            regexp_subst "/$path/s/^rpm[[:space:]]*\[$br\][[:space:]]*([fhr])/rpm \1/" $list
        fi
    fi
}

__fix_alt_sources_list()
{
    # Move the separator after the mirror prefix, keeping URL and distribution distinct.
    local SUBST_PREFIX='s!([[:alpha:]]+:[^[:blank:]]+)[[:blank:]]+(pub(/distributions)?|distributions)[/[:blank:]]+!\1/\2 !'
    local SUBST_ALT_RULE1='s!^(.*)[/ ](ALTLinux|LINUX\@Etersoft)[/[:blank:]]*(Sisyphus)[/ ](x86_64|i586|x86_64-i586|noarch|aarch64) !\1 \2/\3/\4 !gi'
    local SUBST_ALT_RULE2='s!^(.*)[/ ](ALTLinux|LINUX\@Etersoft)[/[:blank:]]*('$__alt_branch_reg'[/ ]branch)[/ ](x86_64|i586|x86_64-i586|noarch|aarch64) !\1 \2/\3/\4 !gi'
    local i

    for i in "$@" ; do
        [ -s "$i" ] || continue
        regexp_subst "/^[[:blank:]]*#/! { $SUBST_PREFIX; $SUBST_ALT_RULE1; $SUBST_ALT_RULE2; }" "$i"

        # don't restore repo sign
        continue

        # Sisyphus uses 'alt' vendor key
        __try_fix_apt_source_list $i alt "ALTLinux\/Sisyphus"
        __try_fix_apt_source_list $i etersoft "Etersoft\/Sisyphus"

        # skip branch replacement for ALT Linux Sisyphus
        [ "$DISTRVERSION" = "Sisyphus" ] && continue

        # add signs for branches
        __try_fix_apt_source_list $i $DISTRVERSION "ALTLinux\/$DISTRVERSION\/branch"
        __try_fix_apt_source_list $i etersoft "Etersoft\/$DISTRVERSION\/branch"
    done
}

epm_repofix()
{

case $BASEDISTRNAME in
    "alt")
        if [ "$PMTYPE" = "dnf-rpm" ] || [ "$PMTYPE" = "dnf5-rpm" ] && ! __alt_dnf_uses_apt_sources ; then
            info 'Nothing to fix for $PMTYPE'
            return
        fi
        [ -n "$quiet" ] || docmd epm repo list
        assure_root

        __fix_alt_sources_list $APT_SOURCES_LIST
        __fix_alt_sources_list $APT_SOURCES_LIST_D/*.list

        [ -n "$quiet" ] || docmd epm repo list
        return
        ;;
esac

case $PMTYPE in
    *)
        fatal 'Have no suitable command for $PMTYPE in epm_repofix()'
        ;;
esac

}

epm_repoclean()
{
    if [ "$PMTYPE" = "dnf-rpm" ] || [ "$PMTYPE" = "dnf5-rpm" ] && ! __alt_dnf_uses_apt_sources ; then
        info 'Nothing to clean for $PMTYPE'
        return
    fi
    epm repo remove tasks
    epm repo remove cdroms
}

# File bin/epm-repoindex:


get_archlist()
{
    echo "noarch"
    echo "$DISTRARCH"
    case $DISTRARCH in
        x86_64)
            echo "i586"
            ;;
    esac
}

__epm_repoindex_alt()
{
    local archlist="i586 x86_64 x86_64-i586 aarch64 noarch"

    local init=''
    local sign=''
    local default_key=''

    while [ -n "$1" ] ; do
        case "$1" in
            --init)
                init='--init'
                ;;
            --sign)
                sign='--sign'
                ;;
            --default-key=*)
                default_key="--default-key=${1#*=}"
                ;;
            --default-key)
                shift
                [ -n "$1" ] || fatal "Missed value for --default-key"
                default_key="--default-key=$1"
                ;;
            --*)
                opt="$1"
                fatal 'Unknown option $opt'
                ;;
            *)
                break
                ;;
         esac
         shift
    done

    epm assure genbasedir apt-repo-tools || fatal
    REPO_DIR="$1"
    # TODO: check if we inside arch dir or RPMS.*
    [ -n "$REPO_DIR" ] || REPO_DIR="$(pwd)"
    if [ -z "$init" ] ; then
        [ -d "$REPO_DIR" ] || fatal 'Repo dir $REPO_DIR does not exist'
    fi

    REPO_NAME="$2"

    # copied from epm-addrepo
    # URL to path/RPMS.addon
    local base="$(basename "$REPO_DIR")"
    if echo "$base" | grep -q "^RPMS\." ; then
        REPO_NAME="$(echo $base | sed -e 's|.*\.||')"
        REPO_DIR="$(dirname "$REPO_DIR")"
    fi

    if [ -z "$REPO_NAME" ] ; then
        # default name
        REPO_NAME="addon"
        # detect name if already exists
        for arch in $archlist ; do
            local rd="$(echo $REPO_DIR/$arch/RPMS.*)"
            [ -d "$rd" ] && REPO_NAME="$(echo "$rd" | sed -e 's|.*\.||')" && break
        done
    fi

    if [ -n "$init" ] ; then
        for arch in $(get_archlist); do
            mkdir -pv "$REPO_DIR/$arch/base/"
            mkdir -pv "$REPO_DIR/$arch/RPMS.$REPO_NAME/"
        done
        return
    fi

    if [ -d "$REPO_DIR/RPMS.$REPO_NAME" ] ; then
        mkdir -pv "$REPO_DIR/base/"
        docmd genbasedir --bloat --progress $sign $default_key --topdir=$(dirname $REPO_DIR) $(basename $REPO_DIR) $REPO_NAME
        return
    fi

    local res=0
    for arch in $archlist; do
        [ -d "$REPO_DIR/$arch/RPMS.$REPO_NAME" ] || continue
        mkdir -pv "$REPO_DIR/$arch/base/"
        docmd genbasedir --bloat --progress $sign $default_key --topdir=$REPO_DIR $arch $REPO_NAME || res=1
    done
    return $res
}

__epm_repoindex_deb()
{
    local init=''
    if [ "$1" = "--init" ] ; then
        init='--init'
        shift
    fi

    local dir="$1"
    docmd mkdir -pv "$dir" || fatal
    assure_exists gzip
    docmd dpkg-scanpackages -t deb "$dir" | gzip | cat > "$dir/Packages.gz"
}


__epm_repoindex_rpmmd()
{
    local dir=''
    local opt
    while [ -n "$1" ] ; do
        opt="$1"
        case "$opt" in
            --init)
                ;;
            --sign|--default-key=*)
                warning '$opt is not supported for $PMTYPE'
                ;;
            -*)
                fatal 'Unknown option $opt'
                ;;
            *)
                [ -n "$dir" ] || dir="$opt"
                ;;
        esac
        shift
    done
    [ -n "$dir" ] || dir="$(pwd)"

    assure_exists createrepo_c
    docmd mkdir -pv "$dir" || fatal
    docmd createrepo_c -v --update "$dir"
}

epm_repoindex()
{

if [ "$1" = "-h" ] || [ "$1" = "--help" ] ; then
    message 'epm repo index - create/update repository index
Usage: epm repo index [options] [path] [name]

Options (ALT Linux):
  --init          create repository structure
  --sign          sign repository
  --default-key=KEY  GPG key for signing

If path is omitted, current directory is used.
If name is omitted, "addon" is used (or detected from existing RPMS.* dir).

Examples:
  epm repo index                    update index in current dir
  epm repo index /srv/repo          update index in /srv/repo
  epm repo index --init /srv/repo myrepo  create new repo structure
  epm repo index --sign /srv/repo   update and sign index
'
    return
fi

case $PMTYPE in
    apt-rpm|apm-rpm)
        __epm_repoindex_alt "$@"
        ;;
    apt-dpkg|aptitude-dpkg)
        __epm_repoindex_deb "$@"
        ;;
    yum-rpm)
        epm install --skip-installed yum-utils createrepo || fatal
        docmd mkdir -pv "$@"
        docmd createrepo -v -s md5 "$@"
        docmd verifytree
        ;;
    dnf-rpm|dnf5-rpm)
        __epm_repoindex_rpmmd "$@"
        ;;
    eoget)
        docmd eoget index "$@"
        ;;
    *)
        fatal 'Have no suitable command for $PMTYPE in epm_repoindex()'
        ;;
esac

}


epm_repocreate()
{
    epm_repoindex --init "$@"
}

# File bin/epm-repolist:


epm_repolist_help()
{
    message 'epm repo list - list package repositories
Usage: epm repo list [options] [pattern]'
    echo ''
    echog 'Options:'
    get_help HELPOPT $SHAREDIR/epm-repolist
}

__cat_apt_sources_list()
{
    local pattern="$1"
    local file="$2"
    test -r "$file" || return
    if echo "$file" | grep -q '\.sources$' ; then
        __convert_deb822_to_oneline "$file" | grep -- "$pattern" | grep -v -- "^ *\$"
    else
        grep -- "$pattern" "$file" | grep -v -- "^ *\$"
    fi
}

__print_apt_sources_list()
{
    local i
    for i in "$@" ; do
        __cat_apt_sources_list "^[^#]*$PKGFORMAT" "$i"
    done
}

__print_apt_sources_list_full()
{
    local i
    for i in "$@" ; do
        __cat_apt_sources_list "^[[:space:]]*#*[[:space:]]*$PKGFORMAT" "$i"
    done
}

__print_apt_sources_list_disabled()
{
    local i
    for i in "$@" ; do
        __cat_apt_sources_list "^[[:space:]]*#[[:space:]]*$PKGFORMAT" "$i"
    done
}

__print_file_header()
{
    set_boldcolor $CYAN
    echo "$1:" >&2
    restore_color
}

__print_apt_sources_list_verbose()
{
    local i content found=''
    for i in "$@" ; do
        content="$(__cat_apt_sources_list "^[^#]*$PKGFORMAT" "$i" | __filter_repos_list $repo_filter_patterns)"
        [ -n "$content" ] || continue
        found=1
        __print_file_header "$i"
        echo "$content" | sed -e 's|^|    |'
    done
    [ -n "$found" ]
}

__print_apt_sources_list_verbose_full()
{
    local i content found=''
    for i in "$@" ; do
        content="$(__cat_apt_sources_list "^[[:space:]]*#*[[:space:]]*$PKGFORMAT" "$i" | __filter_repos_list $repo_filter_patterns)"
        [ -n "$content" ] || continue
        found=1
        __print_file_header "$i"
        # highlight commented lines
        echo "$content" | sed -e 's|^|    |' -e "s|^\(    #.*\)|$(set_color $WHITE)\1$(restore_color)|"
    done
    [ -n "$found" ]
}

__print_apt_sources_list_verbose_disabled()
{
    local i content found=''
    for i in "$@" ; do
        content="$(__cat_apt_sources_list "^[[:space:]]*#[[:space:]]*$PKGFORMAT" "$i" | __filter_repos_list $repo_filter_patterns)"
        [ -n "$content" ] || continue
        found=1
        __print_file_header "$i"
        echo "$content" | sed -e 's|^|    |'
    done
    [ -n "$found" ]
}

print_apt_sources_list()
{
    local LISTS="$APT_ALL_SOURCES_LIST"
    # flagall, flagdisabled are set by epm_repolist()

    if [ -n "$quiet" ] ; then
        if [ -n "$flagall" ] ; then
            __print_apt_sources_list_full $LISTS | __filter_repos_list "$@"
        elif [ -n "$flagdisabled" ] ; then
            __print_apt_sources_list_disabled $LISTS | __filter_repos_list "$@"
        else
            __print_apt_sources_list $LISTS | __filter_repos_list "$@"
        fi
    else
        repo_filter_patterns="$*"
        if [ -n "$flagall" ] ; then
            __print_apt_sources_list_verbose_full $LISTS
        elif [ -n "$flagdisabled" ] ; then
            __print_apt_sources_list_verbose_disabled $LISTS
        else
            __print_apt_sources_list_verbose $LISTS
        fi
    fi
}


epm_repolist()
{

flagall=''
flagdisabled=''

while [ -n "$1" ] ; do
    case "$1" in
        -h|--help)            # HELPOPT: show this help
            epm_repolist_help
            return
            ;;
        -a|--all)             # HELPOPT: show all repos (including disabled/commented)
            flagall=1
            ;;
        -d|--disabled)        # HELPOPT: show only disabled (commented) repos
            flagdisabled=1
            ;;
        --regex|--regexp)     # HELPOPT: use pattern as raw regex (no glob conversion)
            # handled globally in epm via $regexp variable
            ;;
        *)
            break
            ;;
    esac
    shift
done

if __has_backend_syntax "$@" ; then
    __process_backend_arguments epm_repolist "$@"
    return
fi

[ -z "$*" ] || [ "$PMTYPE" = "apt-rpm" ] || [ "$PMTYPE" = "apm-rpm" ] || [ "$PMTYPE" = "apt-dpkg" ] || [ "$PMTYPE" = "dnf-rpm" ] || [ "$PMTYPE" = "dnf5-rpm" ] || fatal "No arguments are allowed here"

case $PMTYPE in
    stplr)
        docmd stplr repo list "$@"
        ;;
    apt-rpm|apm-rpm)
        print_apt_sources_list "$@"
        ;;
    deepsolver-rpm)
        docmd ds-conf
        ;;
    apt-dpkg|aptitude-dpkg)
        print_apt_sources_list "$@"
        ;;
    yum-rpm)
        docmd yum repolist $verbose
        [ -n "$verbose" ] || info "Use --verbose if you need detail information."
        ;;
    dnf-rpm|dnf5-rpm)
        # dnf5 takes repos from sources.list (libdnf5-plugin-apt): look for a source line there
        if [ -n "$*" ] && __alt_dnf_uses_apt_sources ; then
            print_apt_sources_list "$@"
            return
        fi
        local DNFLISTOPTIONS=''
        [ -n "$flagall" ] && DNFLISTOPTIONS="--all"
        [ -n "$flagdisabled" ] && DNFLISTOPTIONS="--disabled"
        if [ -n "$verbose" ] ; then
            docmd $DNFCMD repoinfo $DNFLISTOPTIONS "$@"
        else
            docmd $DNFCMD repolist $DNFLISTOPTIONS "$@"
            info "Use --verbose if you need detail information."
        fi
        ;;
    urpm-rpm)
        docmd urpmq --list-media active --list-url
        ;;
    apk)
        cat /etc/apk/repositories
        ;;
    zypper-rpm)
        docmd zypper sl -d
        ;;
    packagekit)
        docmd pkcon repo-list
        ;;
    emerge)
        docmd eselect profile list
        docmd layman -L
        ;;
    xbps)
        docmd xbps-query -L
        ;;
    winget)
        docmd winget source list
        ;;
    eoget)
        docmd eoget list-repo
        ;;
    pisi)
        docmd pisi list-repo
        ;;
    pacman)
        if [ -f /etc/pacman.d/mirrorlist ] ; then
            docmd grep -v -- "^#\|^$" /etc/pacman.d/mirrorlist | grep "^Server =" | sed -e 's|^Server = ||'
        else
            docmd grep -v -- "^#\|^$" /etc/pacman.conf
        fi
        ;;
    slackpkg)
        docmd grep -v -- "^#\|^$" /etc/slackpkg/mirrors
        ;;
    opkg)
        docmd grep -h -v -- "^#\|^$" /etc/opkg/distfeeds.conf /etc/opkg/customfeeds.conf 2>/dev/null
        ;;
    *)
        fatal 'Have no suitable command for $PMTYPE in epm_repolist()'
        ;;
esac

}

# File bin/epm-repomirrors:


__alt_dnf_has_rpmmd_repos()
{
    case $PMTYPE in
        dnf-rpm|dnf5-rpm)
            ;;
        *)
            return 1
            ;;
    esac
    __get_alt_dnf_repos | grep -q "^rpm-md https\?://"
}

__get_alt_repo_urls()
{
    case $PMTYPE in
        dnf-rpm|dnf5-rpm)
            # dnf5 takes repos from sources.list (libdnf5-plugin-apt)
            if __alt_dnf_uses_apt_sources ; then
                ( quiet=1 ; print_apt_sources_list )
            fi
            # repos from /etc/yum.repos.d (type apt-rpm or rpm-md)
            __get_alt_dnf_repos | cut -d" " -f2
            ;;
        *)
            epm --quiet repo list 2>/dev/null
            ;;
    esac
}

__get_deferred_dir()
{
    __get_alt_repo_urls | sed -nE 's!.*Etersoft/Sisyphus/(Deferred(_BETA|_DEVEL)?)/.*!\1!p' | head -n1
}

__load_alt_mirror_db()
{
    [ -n "$__ALT_MIRROR_DB" ] && return
    local mirror_file="$CONFIGDIR/mirrors-alt.list"
    local dir="$(__get_deferred_dir)"
    if [ -n "$dir" ] ; then
        mirror_file="$CONFIGDIR/mirrors-deferred.list"
        __MIRROR_TEST_PATH="Etersoft/Sisyphus/$dir/x86_64/base/pkglist.classic.xz"
    fi
    if [ -f "$mirror_file" ] ; then
        __ALT_MIRROR_DB="$(grep -v '^#' "$mirror_file" | grep -v '^$')"
        # visible mirrors: everything before "# Legacy" line
        __ALT_MIRROR_DB_VISIBLE="$(sed -n '/^# Legacy/q;p' "$mirror_file" | grep -v '^#' | grep -v '^$')"
    else
        fatal "Mirror list not found: $mirror_file"
    fi
}

__url_to_change_pattern()
{
    echo "$1" | sed -e 's|^https:||' -e 's|/\([^/]*\)$|\\1\1|'
}

__MIRROR_TEST_PATH="Sisyphus/x86_64/base/pkglist.classic.xz"

__alt_mirror_change_pattern()
{
    __load_alt_mirror_db
    local mirror_name="$1"
    echo "$__ALT_MIRROR_DB" | while read -r name url ; do
        [ "$name" = "$mirror_name" ] && __url_to_change_pattern "$url" && break
    done
}

__alt_mirror_url()
{
    __load_alt_mirror_db
    local mirror_name="$1"
    echo "$__ALT_MIRROR_DB" | while read -r name url ; do
        [ "$name" = "$mirror_name" ] && echo "$url" && break
    done
}

__url_to_domain()
{
    echo "$1" | sed -e 's|^[a-z]*://||' -e 's|/.*||'
}

__get_current_mirror()
{
    __load_alt_mirror_db
    local repo_url
    repo_url="$(__get_alt_repo_urls | grep -v "file:/" | head -1)"
    [ -z "$repo_url" ] && return

    local name url domain
    while read -r name url ; do
        [ -z "$name" ] && continue
        domain=$(__url_to_domain "$url")
        case "$repo_url" in
            *"$domain"*)
                echo "$name"
                return
                ;;
        esac
    done <<EOF
$__ALT_MIRROR_DB
EOF
}

__list_mirrors()
{
    __load_alt_mirror_db
    local current_mirror="$1"
    local short="$2"
    local name url
    while read -r name url ; do
        [ -z "$name" ] && continue
        local is_current=0
        [ "$name" = "$current_mirror" ] && is_current=1
        if [ -n "$short" ] ; then
            # short mode: just names
            if [ -n "$tsv" ] ; then
                printf "%s\t%s\n" "$name" "$is_current"
            elif [ "$is_current" = 1 ] ; then
                set_boldcolor $GREEN
                printf "%s " "$name"
                restore_color
            else
                printf "%s " "$name"
            fi
        elif [ -n "$tsv" ] ; then
            printf "%s\t%s\t%s\n" "$name" "$url" "$is_current"
        else
            # full mode: name, marker, url, ip
            local domain ip
            domain=$(__url_to_domain "$url")
            ip=$(a= host "$domain" 2>/dev/null | sed -n 's/.* has address //p' | head -1)
            if [ "$is_current" = 1 ] ; then
                set_boldcolor $GREEN
                printf "%-15s *  %-65s %s\n" "$name" "$url" "$ip"
                restore_color
            else
                printf "%-15s    %-65s %s\n" "$name" "$url" "$ip"
            fi
        fi
    done <<EOF
$__ALT_MIRROR_DB_VISIBLE
EOF
    [ -n "$short" ] && [ -z "$tsv" ] && echo ""
    return 0
}

__measure_speed()
{
    local url="$1"
    local speed
    # eget does 3 measurements with 5 sec timeout, outputs MB/s
    speed=$(eget --timeout 5 --speedtest --tsv "$url" 2>/dev/null | cut -f2)
    [ -n "$speed" ] && echo "$speed" || echo "0"
}

__get_mirror_date()
{
    local url="$1"
    local modified
    modified=$(eget --timeout 5 --get-response "$url" 2>/dev/null | grep -i "^Last-Modified:" | tail -n1 | sed -e 's|^[^:]*: *||' -e 's|\r$||')
    [ -n "$modified" ] || return
    date -d "$modified" +"%Y-%m-%d %H:%M" 2>/dev/null || echo "$modified"
}

__format_speed()
{
    local speed="$1"
    if [ -n "$2" ] ; then
        echo "$2"
    elif [ "$speed" = "0" ] || [ -z "$speed" ] ; then
        echo "error"
    else
        echo "${speed} MB/s"
    fi
}

__test_single_mirror()
{
    local tmpdir="$1"
    local name="$2"
    local mirror_url="$3"
    local test_url="${mirror_url}/${__MIRROR_TEST_PATH}"
    local speed
    speed=$(__measure_speed "$test_url")
    echo "${speed}|${name}|${mirror_url}" > "$tmpdir/$name"
}

__test_all_mirrors()
{
    __load_alt_mirror_db
    local results=""
    # dnf with rpm-md repos can use only mirrors with rpm-md metadata
    local rpmmd_path=""
    __alt_dnf_has_rpmmd_repos && rpmmd_path="${__MIRROR_TEST_PATH%base/*}repodata/repomd.xml"

    # Test each mirror sequentially with live output
    local name url
    while read -r name url ; do
        [ -z "$name" ] && continue
        local test_url="${url}/${__MIRROR_TEST_PATH}"

        # Show testing status (skip in tsv mode)
        [ -z "$tsv" ] && printf "%-15s testing...  %s" "$name" "$url" >&2

        local speed note="" mdate=""
        if [ -n "$rpmmd_path" ] && ! eget --check-url "${url}/${rpmmd_path}" ; then
            speed=0
            note="no rpm-md"
        else
            speed=$(__measure_speed "$test_url")
            [ "$speed" = "0" ] || mdate=$(__get_mirror_date "$test_url")
        fi
        local formatted
        formatted=$(__format_speed "$speed" "$note")

        # Clear line and show result (skip in tsv mode)
        [ -z "$tsv" ] && printf "\r%-15s %12s  %-16s  %s\n" "$name" "$formatted" "$mdate" "$url" >&2

        results="${results}${speed}|${name}|${url}|${note}|${mdate}
"
    done <<EOF
$__ALT_MIRROR_DB_VISIBLE
EOF

    # Sort by speed (descending)
    echo "$results" | sort -t'|' -k1 -rg | grep -v "^$"
}

__format_mirror_results()
{
    local current_mirror="$2"
    echo "$1" | while IFS='|' read -r speed name url note mdate ; do
        [ -z "$name" ] && continue
        local formatted
        formatted=$(__format_speed "$speed" "$note")
        local status=""
        [ "$name" = "$current_mirror" ] && status="*"
        if [ -n "$tsv" ] ; then
            printf "%s\t%s\t%s\t%s\t%s\t%s\n" "$name" "$speed" "$url" "$status" "$note" "$mdate"
        else
            printf "%-15s %12s  %-1s  %-16s  %s\n" "$name" "$formatted" "$status" "$mdate" "$url"
        fi
    done
}

__select_mirror_fzf()
{
    local results="$1"
    local selected

    if is_command fzf && [ -c /dev/tty ] ; then
        selected=$(echo "$results" | \
            fzf --prompt="$(eval_gettext "Select mirror (Enter=apply, Esc=cancel)"): " \
                --header="$(eval_gettext "Current mirror marked with *")" \
                --height=12 \
                --reverse \
                --no-multi)
        if [ -n "$selected" ] ; then
            # Extract mirror name (first field)
            echo "$selected" | awk '{print $1}'
        fi
    else
        # Fallback: numbered menu
        echo "$results" | nl -w2 -s') ' >&2
        echo "" >&2
        printf "%s" "$(eval_gettext "Enter number to switch mirror, or press Enter to cancel"): " >&2
        local choice
        read_tty choice || return 1
        [ -z "$choice" ] && return 1
        local line
        line=$(echo "$results" | sed -n "${choice}p")
        [ -n "$line" ] && echo "$line" | awk '{print $1}'
    fi
}

epm_repomirrors()
{
    local CMD="$1"
    [ -n "$CMD" ] && shift
    case $CMD in
    -h|--help|help)                       # HELPCMD: show this help
        echo "Usage: epm repo mirrors [command]"
        echo "List and test ALT Linux mirrors"
        echo ""
        echo "Commands:"
        get_help HELPCMD "$SHAREDIR/epm-repomirrors"
        return
        ;;
    ""|list)                              # HELPCMD: list available mirrors with URLs (use --short for names only)
        __epm_repomirrors_check_alt
        local current_mirror
        current_mirror=$(__get_current_mirror)
        __list_mirrors "$current_mirror" "$short"
        ;;
    speedtest)                            # HELPCMD: test download speed and show interactive selection
        __epm_repomirrors_check_alt
        __epm_repomirrors_speedtest
        ;;
    auto)                                 # HELPCMD: test speed and automatically switch to fastest mirror
        __epm_repomirrors_check_alt
        __epm_repomirrors_speedtest --auto
        ;;
    *)
        fatal "Unknown command $ epm repo mirrors $CMD"
        ;;
    esac
}

__epm_repomirrors_check_alt()
{
    [ "$BASEDISTRNAME" = "alt" ] || fatal "epm repo mirrors is only supported for ALT Linux"
}

__epm_repomirrors_speedtest()
{
    local opt_auto=""
    [ "$1" = "--auto" ] && opt_auto=1

    local current_mirror
    current_mirror=$(__get_current_mirror)

    # Speed test mode (uses eget --speedtest)
    [ -z "$tsv" ] && info "Testing mirrors speed (3 measurements × 5 sec per mirror)..."

    [ -z "$tsv" ] && echo "" >&2
    local raw results
    raw=$(__test_all_mirrors)
    results=$(__format_mirror_results "$raw" "$current_mirror")
    [ -z "$tsv" ] && echo "" >&2

    # --auto mode: switch to fastest
    if [ -n "$opt_auto" ] ; then
        local fastest
        # skip unavailable mirrors (zero speed)
        fastest=$(echo "$raw" | awk -F'|' '$1 + 0 > 0 { print $2 ; exit }')
        if [ -z "$fastest" ] ; then
            warning 'No available mirrors found'
        elif [ "$fastest" != "$current_mirror" ] ; then
            info "Switching to fastest mirror: $fastest"
            docmd epm repo change "$fastest"
        else
            info "Already using the fastest mirror: $current_mirror"
        fi
        return
    fi

    # TSV mode: just output results
    if [ -n "$tsv" ] ; then
        echo "$results"
        return
    fi

    # Interactive mode: select with fzf
    if [ -z "$non_interactive" ] && is_command fzf && [ -c /dev/tty ] ; then
        local selected
        selected=$(__select_mirror_fzf "$results")
        if [ -n "$selected" ] ; then
            if [ "$selected" = "$current_mirror" ] ; then
                info "Already using mirror: $selected"
            else
                info "Switching to mirror: $selected"
                docmd epm repo change "$selected"
            fi
        fi
    else
        # No fzf or non-interactive: show sorted results
        echo "$results"
    fi
}

# File bin/epm-repopkg:


__epm_repo_pkgadd_alt()
{
    local archlist="i586 x86_64 aarch64 noarch"

    local REPO_DIR="$1"
    shift
    [ -d "$REPO_DIR" ] || fatal 'Can'\''t find repo dir $REPO_DIR.'

    # default name
    REPO_NAME="addon"
    # detect if already exists
    for arch in $archlist ; do
        local rd="$(echo $REPO_DIR/$arch/RPMS.*)"
        [ -d "$rd" ] && REPO_NAME="$(echo "$rd" | sed -e 's|.*\.||')" && break
    done

    [ -n "$1" ] || fatal "Missed package name"

    while [ -s "$1" ] ; do
        arch="$(epm print arch from filename "$1")" || fatal
        # arch hack (it is better to repack firstly)
        [ "$arch" = "i686" ] && arch="i586"
        [ "$arch" = "i386" ] && arch="i586"
        [ -d $REPO_DIR/$arch/RPMS.$REPO_NAME ] || fatal
        #epm checkpkg "$1" || fatal
        # skip, can't check non repo packages correctly
        epm checkpkg "$1"
        cp -v "$1" $REPO_DIR/$arch/RPMS.$REPO_NAME || fatal
        shift
    done

}


__epm_repo_pkgdel_alt()
{
    local archlist="i586 x86_64 aarch64 noarch"

    local REPO_DIR="$1"
    shift
    [ -d "$REPO_DIR" ] || fatal 'Can'\''t find repo dir $REPO_DIR.'

    [ -n "$1" ] || fatal "Missed package name"

    # default name
    REPO_NAME="addon"
    # detect if already exists
    for arch in $archlist ; do
        local rd="$(echo $REPO_DIR/$arch/RPMS.*)"
        [ -d "$rd" ] && REPO_NAME="$(echo "$rd" | sed -e 's|.*\.||')" && break
    done

    while [ -n "$1" ] ; do
        for arch in $archlist ; do
            local rd="$REPO_DIR/$arch/RPMS.$REPO_NAME"
            [ -d $REPO_DIR/$arch/RPMS.$REPO_NAME ] || continue
            for i in $rd/$1* ; do
                [ -e "$i" ] || continue
                [ "$1" = "$(epm print name for package $i)" ] || continue
                [ -z "$__repo_replace_arch" ] || [ "$__repo_replace_arch" = "$(epm print arch for package "$i")" ] || continue
                rm -v "$i"
            done
        done
        shift
    done

}


__epm_repo_pkgadd_rpmmd()
{
    local REPO_DIR="$1"
    shift
    [ -d "$REPO_DIR" ] || fatal 'Can'\''t find repo dir $REPO_DIR.'
    [ -n "$1" ] || fatal "Missed package name"
    while [ -s "$1" ] ; do
        cp -v "$1" "$REPO_DIR/" || fatal
        shift
    done
}

__epm_repo_pkgdel_rpmmd()
{
    local REPO_DIR="$1"
    shift
    [ -d "$REPO_DIR" ] || fatal 'Can'\''t find repo dir $REPO_DIR.'
    [ -n "$1" ] || fatal "Missed package name"
    local i
    while [ -n "$1" ] ; do
        for i in "$REPO_DIR"/$1*.rpm ; do
            [ -e "$i" ] || continue
            [ "$1" = "$(epm print name for package "$i")" ] || continue
            [ -z "$__repo_replace_arch" ] || [ "$__repo_replace_arch" = "$(epm print arch for package "$i")" ] || continue
            rm -v "$i"
        done
        shift
    done
}

__epm_repo_pkgupdate_alt()
{
    local __repo_kind="${__repo_kind:-alt}"
    local dir="$1"
    shift
    # A task or a wildcard can contain several versions of the same package.
    # Keep only the newest EVR for each name/architecture pair.
    local selected_dir candidate candidate_name candidate_arch candidate_epoch candidate_evr
    local selected_file selected_evr selected_package comparison
    # pkgupdate replaces one architecture; standalone pkgdel still removes all.
    local __repo_replace_arch
    selected_dir="$(mktemp -d)" || fatal "Cannot create temp directory"

    for candidate in "$@" ; do
        candidate_name="$(epm print name for package "$candidate")" || fatal
        candidate_arch="$(epm print arch for package "$candidate")" || fatal
        candidate_epoch="$(epm print field epoch for package "$candidate")" || fatal
        [ "$candidate_epoch" = "(none)" ] && candidate_epoch=0
        candidate_evr="$candidate_epoch:$(epm print version-release for package "$candidate")" || fatal
        selected_file="$selected_dir/$candidate_name.$candidate_arch"

        if [ -s "$selected_file" ] ; then
            selected_evr="$(sed -n '1p' "$selected_file")"
            comparison="$(epm print compare version "$selected_evr" "$candidate_evr")" || fatal
            [ "$comparison" -ge 0 ] && continue
        fi
        printf '%s\n%s\n' "$candidate_evr" "$candidate" > "$selected_file"
    done

    for selected_file in "$selected_dir"/* ; do
        [ -s "$selected_file" ] || continue
        selected_package="$(sed -n '2p' "$selected_file")"
        candidate_name="$(epm print name for package "$selected_package")" || fatal
        __repo_replace_arch="$(epm print arch for package "$selected_package")" || fatal
        __epm_repo_pkgdel_$__repo_kind "$dir" "$candidate_name"
        __epm_repo_pkgadd_$__repo_kind "$dir" "$selected_package"
    done
    rm -rf "$selected_dir"
}



__download_task_rpms()
{
    local tmpdir="$1"
    shift

    local arg task pkg_filter
    for arg in "$@" ; do
        task="$(get_tasknumber_from_arg "$arg")"
        pkg_filter="$(get_pkgname_from_taskarg "$arg")"
        [ -n "$task" ] || continue

        get_task_status "$task" || continue

        local plan
        plan="$(fetch_url $ALTTASKURL/$task/plan/add-bin)" || continue

        echo "$plan" | grep -E "	($DISTRARCH|noarch)	" | while IFS='	' read -r pname pver parch pfile ppath prest ; do
            [ -n "$pkg_filter" ] && [ "$pname" != "$pkg_filter" ] && continue
            docmd eget -O "$tmpdir/$pfile" "$ALTTASKURL/$task/$ppath" || warning "Failed to download $pfile"
        done
    done
}

__epm_repo_pkgadd_from_task()
{
    local dir="$1"
    shift

    local tmpdir
    tmpdir="$(mktemp -d)" || fatal "Cannot create temp directory"
    __download_task_rpms "$tmpdir" "$@"
    # check if any RPMs were downloaded
    set +f
    local rpms
    rpms=$(echo "$tmpdir"/*.rpm)
    if [ "$rpms" = "$tmpdir/*.rpm" ] ; then
        rm -rf "$tmpdir"
        fatal "No packages downloaded from task(s)"
    fi
    __epm_repo_pkgadd_${__repo_kind:-alt} "$dir" $tmpdir/*.rpm
    rm -rf "$tmpdir"
}

epm_repo_pkgadd()
{

case $PMTYPE in
    apt-rpm|apm-rpm)
        local dir="$1"
        shift
        if is_taskarg "$@" ; then
            __epm_repo_pkgadd_from_task "$dir" "$@"
        else
            __epm_repo_pkgadd_alt "$dir" "$@"
        fi
        ;;
    dnf-rpm|dnf5-rpm)
        local dir="$1"
        shift
        if is_taskarg "$@" ; then
            __repo_kind=rpmmd __epm_repo_pkgadd_from_task "$dir" "$@"
        else
            __epm_repo_pkgadd_rpmmd "$dir" "$@"
        fi
        ;;
    *)
        fatal 'Have no suitable command for $PMTYPE in epm_repo_pkgadd()'
        ;;
esac

}


__epm_repo_pkgupdate_from_task()
{
    local dir="$1"
    shift

    local tmpdir
    tmpdir="$(mktemp -d)" || fatal "Cannot create temp directory"
    __download_task_rpms "$tmpdir" "$@"
    # check if any RPMs were downloaded
    set +f
    local rpms
    rpms=$(echo "$tmpdir"/*.rpm)
    if [ "$rpms" = "$tmpdir/*.rpm" ] ; then
        rm -rf "$tmpdir"
        fatal "No packages downloaded from task(s)"
    fi
    __epm_repo_pkgupdate_alt "$dir" $tmpdir/*.rpm
    rm -rf "$tmpdir"
}

epm_repo_pkgupdate()
{

case $PMTYPE in
    apt-rpm|apm-rpm)
        local dir="$1"
        shift
        if is_taskarg "$@" ; then
            __epm_repo_pkgupdate_from_task "$dir" "$@"
        else
            __epm_repo_pkgupdate_alt "$dir" "$@"
        fi
        ;;
    dnf-rpm|dnf5-rpm)
        local dir="$1"
        shift
        if is_taskarg "$@" ; then
            __repo_kind=rpmmd __epm_repo_pkgupdate_from_task "$dir" "$@"
        else
            __repo_kind=rpmmd __epm_repo_pkgupdate_alt "$dir" "$@"
        fi
        ;;
    *)
        fatal 'Have no suitable command for $PMTYPE in epm_repo_pkgupdate()'
        ;;
esac

}


epm_repo_pkgdel()
{

case $PMTYPE in
    apt-rpm|apm-rpm)
        __epm_repo_pkgdel_alt "$@"
        ;;
    dnf-rpm|dnf5-rpm)
        __epm_repo_pkgdel_rpmmd "$@"
        ;;
    *)
        fatal 'Have no suitable command for $PMTYPE in epm_repo_pkgdel()'
        ;;
esac

}

epm_put_to_repo()
{
    epm_repo_pkgupdate "$put_to_repo" "$@"
}

# File bin/epm-reposave:



SAVELISTDIR=$epm_vardir/eepm-etc-save
__save_alt_repo_lists()
{
    assure_root
    info 'Creating copy of all sources lists to $SAVELISTDIR ...'
    local i
    rm -rf $verbose $SAVELISTDIR 2>/dev/null
    mkdir -p $SAVELISTDIR/apt/ $SAVELISTDIR/apt/sources.list.d/
    for i in $APT_ALL_SOURCES_LIST ; do
        [ -s "$i" ] || continue
        local DD="$(echo "$i" | sed -e "s|/etc|$SAVELISTDIR|")"
        cp -af $verbose "$i" "$DD" || fatal 'Can'\''t save apt source list files to $SAVELISTDIR'
    done
}

__restore_alt_repo_lists()
{
    assure_root
    info 'Restoring copy of all sources lists from $SAVELISTDIR ...'
    local i
    [ -d "$SAVELISTDIR/apt" ] || return 0

    mkdir -p /etc/apt/ /etc/apt/sources.list.d/
    for i in $SAVELISTDIR/apt/sources.list $SAVELISTDIR/apt/sources.list.d/*.list $SAVELISTDIR/apt/sources.list.d/*.sources ; do
        [ -s "$i" ] || continue
        local DD="$(echo "$i" | sed -e "s|$SAVELISTDIR|/etc|")"
        # restore only if there are differences
        if diff -q "$i" "$DD" >/dev/null ; then
            rm -f $verbose "$i"
        else
            mv $verbose "$i" "$DD" || warning 'Can'\''t restore $i file'
        fi
    done
    rmdir "$SAVELISTDIR/apt/sources.list.d" "$SAVELISTDIR/apt"
}

__save_yum_repo_lists()
{
    assure_root
    info 'Creating copy of all repo files to $SAVELISTDIR ...'
    rm -rf $verbose $SAVELISTDIR 2>/dev/null
    mkdir -p $SAVELISTDIR/yum.repos.d/
    local i
    for i in /etc/yum.repos.d/*.repo ; do
        [ -s "$i" ] || continue
        cp -af $verbose "$i" $SAVELISTDIR/yum.repos.d/ || fatal 'Can'\''t save repo files to $SAVELISTDIR'
    done
}

__restore_yum_repo_lists()
{
    assure_root
    [ -d "$SAVELISTDIR/yum.repos.d" ] || return 0
    info 'Restoring copy of all repo files from $SAVELISTDIR ...'
    local i
    # remove repo files added after save
    for i in /etc/yum.repos.d/*.repo ; do
        [ -e "$i" ] || continue
        [ -e "$SAVELISTDIR/yum.repos.d/$(basename "$i")" ] || rm -f $verbose "$i"
    done
    mkdir -p /etc/yum.repos.d/
    for i in $SAVELISTDIR/yum.repos.d/*.repo ; do
        [ -e "$i" ] || continue
        mv -f $verbose "$i" /etc/yum.repos.d/ || warning 'Can'\''t restore $i file'
    done
    rmdir "$SAVELISTDIR/yum.repos.d"
}

__on_error_restore_alt_repo_lists()
{
    warning "An error occurred..."
    epm repo restore
}

try_change_alt_repo()
{
    epm repo save || fatal
    trap __on_error_restore_alt_repo_lists EXIT
}

end_change_alt_repo()
{
    trap - EXIT
}



epm_reposave()
{
case $PMTYPE in
    apt-*|apm-*)
        if ! is_root ; then
            sudoepm repo save
            return
        fi
        __save_alt_repo_lists
        ;;
    dnf-*|dnf5-*|yum-*)
        if ! is_root ; then
            sudoepm repo save
            return
        fi
        __save_yum_repo_lists
        ;;
    *)
        fatal 'Have no suitable command for $PMTYPE in epm_reposave()'
        ;;
esac

}

epm_reporestore()
{
case $PMTYPE in
    apt-*|apm-*)
        if ! is_root ; then
            sudoepm repo restore
            return
        fi
        __restore_alt_repo_lists
        ;;
    dnf-*|dnf5-*|yum-*)
        if ! is_root ; then
            sudoepm repo restore
            return
        fi
        __restore_yum_repo_lists
        ;;
    *)
        fatal 'Have no suitable command for $PMTYPE in epm_reporestore()'
        ;;
esac

}

epm_reporeset()
{
case $BASEDISTRNAME in
    alt)
        sudoepm repo set $DISTRVERSION
        return
        ;;
    astra)
        sudoepm repo set astra
        return
        ;;
esac

case $PMTYPE in
    winget)
        sudocmd winget source reset
        ;;
    *)
        fatal 'Have no suitable command for $PMTYPE in epm_reporeset()'
        ;;
esac

}


epm_repostatus()
{
case $PMTYPE in
    apt-*|apm-*)
        if [ -n "$short" ] ; then
            local days
            days="$(__epm_check_apt_db_days)" && return 0
            echo "$days"
            return 1
        else
            local days
            days="$(__epm_check_apt_db_days)" && info "APT database is actual." && return 0
            info 'APT database is $days.'
            return 1
        fi
        ;;
    dnf-rpm|dnf5-rpm)
        local days
        if [ -n "$short" ] ; then
            days="$(__epm_check_dnf_db_days)" && return 0
            echo "$days"
            return 1
        fi
        days="$(__epm_check_dnf_db_days)" && info "$PMTYPE metadata is actual." && return 0
        info '$PMTYPE metadata is $days.'
        return 1
        ;;
    *)
        fatal 'Have no suitable command for $PMTYPE in epm_repostatus()'
        ;;
esac
}

# File bin/epm-requires:


__epm_filter_out_base_alt_reqs()
{
    grep -E -v "(^rpmlib\(|^/bin/sh|^/bin/bash|^rtld\(GNU_HASH\)|ld-linux)" | grep -E -v " or " | sed -e 's/\(\.so[.0-9]*\)([^)]\+)/\1()/g' | sort -u
}

__epm_filter_debian_reqs()
{
    grep -v '^lib' | grep -v '^rpmlib(' | grep -v '^/' | sed -e 's| .*||' | sort -u | tr '\n' ', ' | sed -e 's/,$//' -e 's/^,//'
}

__epm_alt_rpm_requires()
{
    if [ -n "$short" ] ; then
        # TODO see also rpmreqs from etersoft-build-utils
        docmd rpm -q --requires "$@" | __epm_filter_out_base_alt_reqs | sed -e "s| .*||"
    else
        docmd rpm -q --requires "$@" | __epm_filter_out_base_alt_reqs
    fi
}

get_linked_shared_libs()
{
    assure_exists readelf binutils >&2
    #is_command readelf || fatal "Can't get required shared library: readelf is missed. Try install binutils package."
    #ldd "$exe" | sed -e 's|[[:space:]]*||' | grep "^lib.*[[:space:]]=>[[:space:]]\(/usr/lib\|/lib\)" | sed -e 's|[[:space:]].*||'
    LC_ALL=C a="" readelf -d "$1" | grep "(NEEDED)" | grep "Shared library:" | sed -e 's|.*Shared library: \[||' -e 's|\]$||' | grep "^lib"
}

__epm_elf32_requires()
{
    get_linked_shared_libs "$1"
}

__epm_elf64_requires()
{
    get_linked_shared_libs "$1" | sed -e 's|$|()(64bit)|'
}

__epm_elf_requires()
{
    local i
    if [ -n "$direct" ] ; then
        for i in $* ; do
            get_linked_shared_libs $i
        done
        return
    fi

    for i in $* ; do
        case "$(get_elf_class "$i")" in
            32)
                __epm_elf32_requires "$i"
                ;;
            64)
                __epm_elf64_requires "$i"
                ;;
            *)
                warning 'Unknown ELF binary $i'
                ;;
        esac
    done
}

epm_requires_files()
{
    local pkg_files="$*"
    [ -n "$pkg_files" ] || return

    local fl
    for fl in $pkg_files ; do
        local PKGTYPE="$(get_package_type $fl)"

        case "$PKGTYPE" in
            rpm)
                assure_exists rpm >/dev/null
                __epm_alt_rpm_requires -p $fl
                ;;
            deb)
                assure_exists dpkg >/dev/null
                a='' docmd dpkg -I $fl | grep "^ *Depends:" | sed "s|^ *Depends:||g"
                ;;
            eopkg)
                showcmd eopkg info $fl
                LC_ALL=C a='' eopkg info $fl | grep "^Dependencies" | head -n1 | sed -e "s|Dependencies[[:space:]]*: ||"
                ;;
            pisi)
                showcmd pisi info $fl
                LC_ALL=C a='' pisi info $fl | grep "^Dependencies" | head -n1 | sed -e "s|Dependencies[[:space:]]*: ||"
                ;;
            ELF)
                __epm_elf_requires $fl
                ;;
            *)
                warning "Have no suitable command for handle file $fl with .$PKGTYPE in epm_requires()"
                ;;
        esac
    done
}

epm_requires_names()
{
    local pkg_names="$*"
    local CMD
    [ -n "$pkg_names" ] || return

case $PMTYPE in
    apt-rpm)
        # FIXME: need fix for a few names case
        # FIXME: too low level of requires name (libSOME.so)
        if is_installed $pkg_names ; then
            assure_exists rpm >/dev/null
            __epm_alt_rpm_requires $pkg_names
            return
        else
            set_aptcache
            if [ -n "$verbose" ] ; then
                CMD="$APTCACHE depends"
            else
                if [ -n "$short" ] ; then
                    LC_ALL=C docmd $APTCACHE depends $pkg_names | grep "Depends:" | sed -e 's|, |\n|g' -e "s|.*Depends: ||" -e "s|<\(.*\)>|\1|" | __epm_filter_out_base_alt_reqs | sed -e "s| .*||"
                else
                    LC_ALL=C docmd $APTCACHE depends $pkg_names | grep "Depends:" | sed -e 's|, |\n|g' -e "s|.*Depends: ||" -e "s|<\(.*\)>|\1|" | __epm_filter_out_base_alt_reqs
                fi
                return
            fi
        fi
        ;;
    apm-rpm)
        # FIXME: need fix for a few names case
        # FIXME: too low level of requires name (libSOME.so)
        if is_installed $pkg_names ; then
            assure_exists rpm >/dev/null
            __epm_alt_rpm_requires $pkg_names
            return
        else
            if [ -n "$short" ] ; then
                docmd apm system info --full --format=json $pkg_names | parse_json_values "data packageInfo depends" | __epm_filter_out_base_alt_reqs | sed -e "s| .*||"
            else
                docmd apm system info --full --format=json $pkg_names | parse_json_values "data packageInfo depends" | __epm_filter_out_base_alt_reqs
            fi
            return
        fi
        ;;
    packagekit)
        CMD="pkcon required-by"
        ;;
    #zypper-rpm)
    #    # FIXME: use hi level commands
    #    CMD="rpm -q --requires"
    #    ;;
    urpm-rpm)
        CMD="urpmq --requires"
        ;;
    yum-rpm)
        if is_installed $pkg_names ; then
            CMD="rpm -q --requires"
        else
            CMD="yum deplist"
        fi
        ;;
    dnf-rpm|dnf5-rpm)
        if is_installed $pkg_names ; then
            if [ "$BASEDISTRNAME" = "alt" ] ; then
                __epm_alt_rpm_requires $pkg_names
                return
            fi
            CMD="rpm -q --requires"
        else
            CMD="$DNFCMD repoquery --requires"
            if [ "$BASEDISTRNAME" = "alt" ] ; then
                if [ -n "$short" ] ; then
                    docmd $CMD $pkg_names | __epm_filter_out_base_alt_reqs | sed -e "s| .*||"
                else
                    docmd $CMD $pkg_names | __epm_filter_out_base_alt_reqs
                fi
                return
            fi
        fi
        ;;
    pacman)
        assure_exists pactree pacman-contrib
        CMD="pactree"
        ;;
    apt-dpkg|aptitude-dpkg)
        # FIXME: need fix for a few names case
        if is_installed $pkg_names ; then
            showcmd dpkg -s $pkg_names
            a='' dpkg -s $pkg_names | grep "^Depends:" | sed "s|^Depends:||g"
            return
        else
            set_aptcache
            CMD="$APTCACHE depends"
        fi
        ;;
    emerge)
        assure_exists equery
        CMD="equery depgraph"
        ;;
    homebrew)
        #docmd brew info $pkg_names | grep "^Required: " | sed -s "|s|^Requires: ||"
        docmd brew deps $pkg_names
        return
        ;;
    pkgng)
        #CMD="pkg rquery '%dn-%dv'"
        CMD="pkg info -d"
        ;;
    opkg)
        CMD="opkg depends"
        ;;
    eopkg)
        showcmd eopkg info $pkg_names
        LC_ALL=C a='' eopkg info $pkg_names | grep "^Dependencies" | sed -e "s|Dependencies[[:space:]]*: ||"
        return
        ;;
    pisi)
        showcmd pisi info $pkg_names
        LC_ALL=C a='' pisi info $pkg_names | grep "^Dependencies" | sed -e "s|Dependencies[[:space:]]*: ||"
        return
        ;;
    xbps)
        CMD="xbps-query -x"
        ;;
    aptcyg)
        #CMD="apt-cyg depends"
        # print show version
        docmd apt-cyg show $pkg_names | grep "^requires: " | sed "s|^requires: ||g"
        return
        ;;
    *)
        fatal 'Have no suitable command for $PMTYPE in epm_requires()'
        ;;
esac


docmd $CMD $pkg_names

}

epm_requires()
{
    # if possible, it will put pkg_urls into pkg_files or pkg_names
    if [ -n "$pkg_urls" ] ; then
        __handle_pkg_urls_to_checking
    fi

    [ -n "$pkg_filenames" ] || fatal "Requires: package name is missed"

    if [ -n "$debian" ] ; then
        ( epm_requires_files $pkg_files ; epm_requires_names $(print_name $pkg_names) ) | __epm_filter_debian_reqs
    else
        epm_requires_files $pkg_files
        # shellcheck disable=SC2046
        epm_requires_names $(print_name $pkg_names)
    fi
}

# File bin/epm-restore:


__epm_restore_print_comment()
{
    echo "#$2 generated by 'epm restore --dry-run' from $(basename $(dirname $(realpath "$1")))/$(basename "$1")$3"
}

__epm_filter_pip_to_rpm()
{
    tr "A-Z" "a-z" | sed -e "s|_|-|g" -e "s|^python[-_]||" -e "s|python$||" \
        -e "s|bs4|beautifulsoup4|" \
        -e "s|pillow|Pillow|" \
        -e "s|sqlalchemy|SQLAlchemy|" \
        -e "s|flask-SQLAlchemy|flask_sqlalchemy|" \
        -e "s|redis|redis-py|" \
        -e "s|pyjwt|jwt|" \
        -e "s|pymonetdb|monetdb|" \
        -e "s|pyyaml|yaml|" \
        -e "s|flask-migrate|Flask-Migrate|" \
        -e "s|twisted|twisted-core|" \
        -e "s|pymacaroons|pymacaroons-pynacl|" \
        -e "s|pygments|Pygments|" \
        -e "s|memcached|memcache|" \
        -e "s|pyinstaller||" \
        -e "s|pyopenssl|OpenSSL|"
}

fill_sign()
{
    local sign="$1"
    echo "$2" | grep -E -- "$sign[[:space:]]*[0-9.]+?" | sed -E -e "s|.*$sign[[:space:]]*([0-9.]+?).*|\1|"
}


__epm_pmtype_enforces_install_version()
{
    case $PMTYPE in
        apt-rpm|apm-rpm|apt-dpkg|aptitude-dpkg|apk) return 0 ;;
        *) return 1 ;;
    esac
}

__epm_restore_glue_version()
{
    if __epm_pmtype_enforces_install_version ; then
        sed -e 's| ||g'
    else
        cut -d' ' -f 1
    fi
}

__epm_restore_emit()
{
    local macro="$1" name="$2" vspec="$3"
    if [ -n "$dryrun" ] ; then
        echo "$macro $name${vspec:+ $vspec}"
    elif [ -n "$vspec" ] && __epm_pmtype_enforces_install_version ; then
        echo "$name$(printf '%s' "$vspec" | tr -d ' ')"
    else
        echo "$name"
    fi
}

__epm_pi_sign_to_rpm()
{
    local t="$1"
    local l="$2"
    local equal="$3"
    [ -n "$equal" ] || equal=">="

    local pi=''
    local sign ll
    for sign in "<=" "<" ">=" ">" "==" "!=" "~="; do
        ll=$(fill_sign "$sign" "$l")
        [ -n "$ll" ] || continue
        [ "$sign" = "==" ] && sign="$equal"
        [ "$sign" = "~=" ] && sign="$equal"
        [ "$sign" = "!=" ] && sign=">="
        [ -n "$pi" ] && pi="$pi
"
        pi="$pi$t $sign $ll"
    done
    [ -n "$pi" ] || pi="$t"
    echo "$pi"
}

__epm_get_array_name()
{
    echo "$*" | grep "=" | head -n1 | sed -e 's| *=.*||'
}

__epm_lineprint_python_array()
{
    local a="$*"
    [ -n "$a" ] || return
    local name="$(__epm_get_array_name "$a")"
    (echo "$a" | sed -E -e 's@(\]|\)).*@\1@' ; echo "print('\n'.join($name))" ) | ( a= python3 - || a= python - )
}

__epm_restore_convert_to_rpm_notation()
{
    local equal="$1"
    local l
    while read l ; do
        if echo "$l" | grep -q 'platform_python_implementation != "PyPy"' ; then
            [ -n "$verbose" ] && warning '    $t is not PyPi requirement, skipped'
            continue
        fi
        if echo "$l" | grep -q 'sys_platform == "darwin"' ; then
            [ -n "$verbose" ] && warning '    $t is darwin only requirement, skipped'
            continue
        fi
        if echo "$l" | grep -q 'sys_platform == "win32"' ; then
            [ -n "$verbose" ] && warning '    $t is win32 only requirement, skipped'
            continue
        fi
        if echo "$l" | grep -q "; *python_version *< *['\"]3" ; then
            [ -n "$verbose" ] && warning '    $t is python2 only requirement, skipped'
            continue
        fi
        if echo "$l" | grep -q "; *python_version *<= *['\"]2\." ; then
            [ -n "$verbose" ] && warning '    $t is python2 only requirement, skipped'
            continue
        fi
        # drop various "python_version > '3.5'"
        l="$(echo "$l" | sed -e "s| *;.*||")"
        if echo "$l" | grep -qE "^ *#" || [ -z "$l" ] ; then
            continue
        fi
        local t="$(echo "$l" | sed -E -e "s|[[:space:]]*[<>!=~]+.*||" -e "s| *#.*||" | __epm_filter_pip_to_rpm)"
        [ -n "$t" ] || continue
        # until new section
        if echo "$l" | grep -qE "^\[" ; then
            break
        fi
        # if dependency_links URLs, use egg name
        if echo "$l" | grep -qE "://" ; then
            if echo "$l" | grep -q "#egg=" ; then
                t="$(echo "$l" | sed -e "s|.*#egg=||" -e "s|\[.*||" | __epm_filter_pip_to_rpm)"
            else
                warning "    skipping URL $l ..."
                continue
            fi
        fi

        __epm_pi_sign_to_rpm "$t" "$l" "$equal"
    done
}

__epm_restore_pip()
{
    local req_file="$1"
    local reqmacro
    local ilist

    if [ -n "$dryrun" ] ; then
        reqmacro="%py3_use"
        basename "$req_file" | grep -E -q "(dev|test|coverage)" && reqmacro="%py3_buildrequires"
        echo
        __epm_restore_print_comment "$req_file"
        cat $req_file | __epm_restore_convert_to_rpm_notation | sed -e "s|^|$reqmacro |"
        return
    else
        info 'Install requirements from $req_file ...'
        ilist="$(cat $req_file | __epm_restore_convert_to_rpm_notation | __epm_restore_glue_version | sed -e "s|^|python3-module-|")"
    fi

    ilist="$(estrlist list $ilist)"
    docmd epm install $ilist
}

__epm_restore_print_toml()
{
    local lt
    lt=$(mktemp) || fatal
    remove_on_exit $lt
cat <<EOF >$lt

import sys
import toml

if len(sys.argv) < 2:
	raise Exception('Run me with a file')

pyproject = sys.argv[1]

c = toml.load(pyproject)
try:
	n = c["tool"]["poetry"]["dependencies"]
	for key, value in n.items():
		if isinstance(value, dict):
			print('\n' + key + ' ' , value["version"])
		else:
			print('\n' + key + ' ' + value)
except:
	n = c["project"]["dependencies"]
	for t in n:
		print('\n' + t)
EOF
    a= python3 $lt "$1"
}

__epm_restore_print_pyproject()
{
    local req_file="$1"
    __epm_restore_print_toml "$req_file" | __epm_restore_convert_to_rpm_notation | sed -e 's|\*||' -e 's|\^|>= |'
}

__epm_restore_pyproject()
{
    local req_file="$1"
    local reqmacro
    local ilist

    if [ -n "$dryrun" ] ; then
        reqmacro="%py3_use"
        echo
        __epm_restore_print_comment "$req_file"
        __epm_restore_print_pyproject "$req_file" | sed -e "s|^|$reqmacro |"
        return
    else
        info "Install requirements from $req_file ..."
        ilist="$(__epm_restore_print_pyproject "$req_file" | __epm_restore_glue_version | sed -e "s|^|python3-module-|")"
    fi

    ilist="$(estrlist list $ilist)"
    docmd epm install $ilist
}

__eresection()
{
    rhas "$1" "[[:space:]]*$2[[:space:]]*=[[:space:]]*[\[(]"
}

__epm_restore_setup_py()
{
    local req_file="$1"
    if [ -z "$dryrun" ] ; then
        info "Install requirements from $req_file ..."
    fi

    local ar=''
    local ilist=''
    local reqmacro
    local section=''
    while read l ; do
        if rhas "$l" "^ *#" ; then
            continue
        fi
        # start of section
        if __eresection "$l" "REQUIREMENTS" ; then
            reqmacro="%py3_use"
            section="$l"
        fi
        if __eresection "$l" "install_requires" ; then
            reqmacro="%py3_use"
            section="$l"
        fi
        if __eresection "$l" "setup_requires" ; then
            reqmacro="%py3_buildrequires"
            section="$l"
        fi
        if __eresection "$l" "tests_require" ; then
            reqmacro="%py3_buildrequires"
            section="$l"
        fi
        if [ -n "$section" ] ; then
            ar="$ar
$l"
        fi

        # not end of section
        if [ -z "$section" ] || ! rhas "$l" "(\]|\)),*" ; then
            continue
        fi

        if [ -n "$dryrun" ] ; then
            echo
            __epm_restore_print_comment "$req_file" "" " $(__epm_get_array_name "$section")"
            __epm_lineprint_python_array "$ar" | __epm_restore_convert_to_rpm_notation ">=" | sed -e "s|^|$reqmacro |"
        else
            ilist="$ilist $(__epm_lineprint_python_array "$ar" | __epm_restore_convert_to_rpm_notation ">=" | __epm_restore_glue_version | sed -e "s|^|python3-module-|")"
        fi
        section=''
        ar=''
    done < $req_file

    if [ -n "$dryrun" ] ; then
        return
    fi

    ilist="$(estrlist list $ilist)"
    docmd epm install $ilist
}

__epm_print_npm_list()
{
    local reqmacro="$1"
    local req_file="$2"
    local l name ver vspec cleanver
    while read l ; do
        # "tap": "^14.10.7"
        echo "$l" | grep -q '"\(.*\)": "\(.*\)"' || continue
        name="$(echo "$l" | sed -e 's|.*"\(.*\)": ".*|\1|')"
        [ -z "$name" ] && continue
        ver="$(echo "$l" | sed -e 's|.*"\(.*\)": "\(.*\)".*|\2|')" #'
        # npm versions: ^X.Y.Z (caret), ~X.Y.Z (tilde), bare X.Y.Z → lower bound ">= X.Y.Z".
        vspec=''
        if echo "$ver" | grep -qE "^[\^~]?[0-9]" ; then
            cleanver="$(echo "$ver" | sed -e 's|^[\^~]||')"
            vspec=">= $cleanver"
        fi
        __epm_restore_emit "$reqmacro" "node-$name" "$vspec"
    done < $req_file
}


__epm_print_perl_list()
{
    local reqmacro="$1"
    local req_file="$2"
    local l name ver vspec
    for l in $(cat) ; do
        # perl(Class::ErrorHandler)>=0
        echo "$l" | grep -q '^perl(' || continue
        name="$(echo "$l" | sed -e 's|>=.*||' -e 's|::|/|g' -e 's|)|.pm)|')"
        [ -z "$name" ] && continue
        [ "$name" = "perl(perl.pm)" ] && continue
        ver="$(echo "$l" | sed -e 's|.*>=||')"
        vspec=''
        [ "$ver" = "0" ] || vspec=">= $ver"
        __epm_restore_emit "$reqmacro" "$name" "$vspec"
    done < $req_file
}


__epm_print_nupkg_list()
{
    local req_file="$1"
    local n name req other vspec
    a= dotnet list "$req_file" package | grep "^   > " | while read n name req other ; do
        vspec=''
        [ -n "$req" ] && vspec=">= $req"
        __epm_restore_emit "BuildRequires:" "nupkg($name)" "$vspec"
    done
}

__epm_restore_nupkg()
{
    local req_file="$1"
    if [ -n "$dryrun" ] ; then
        echo "# generated via dotnet list $(basename $(dirname $(realpath "$req_file")))/$(basename "$req_file") package"
        __epm_print_nupkg_list $req_file
        return
    fi

    info "Install requirements from $req_file ..."
    ilist=$(__epm_print_nupkg_list $req_file)
    ilist="$(estrlist list $ilist)"
    docmd epm install $ilist
}

__epm_print_meson_list()
{
    local reqmacro="$1"
    local req_file="$2"
    local name sign ver other vspec
    while read name sign ver other ; do
        # gtk4-wayland
        # gtk4 >= 4.6
        [ -n "$other" ] && continue
        vspec=''
        [ -n "$sign" ] && [ -n "$ver" ] && vspec="$sign $ver"
        __epm_restore_emit "$reqmacro" "pkgconfig($name)" "$vspec"
    done < $req_file
}

__epm_restore_meson()
{
    local req_file="$1"
    if [ -n "$dryrun" ] ; then
        local lt
        lt=$(mktemp) || fatal
        remove_on_exit $lt
        echo
        __epm_restore_print_comment "$req_file" " dependency"
        grep "dependency(" $req_file | sed -e 's|.*dependency(||' -e 's|).*||' -e 's|, required.*||' -e 's|, version:||' -e "s|'||g" >$lt
        __epm_print_meson_list "BuildRequires:" $lt
        rm -f $lt
        return
    fi

    info "Install requirements from $req_file ..."
    local lt
    lt=$(mktemp) || fatal
    remove_on_exit $lt
    grep "dependency(" $req_file | sed -e 's|.*dependency(||' -e 's|).*||' -e 's|, required.*||' -e 's|, version:||' -e "s|'||g" >$lt
    ilist="$ilist $(__epm_print_meson_list "" $lt)"

    rm -f $lt
    docmd epm install $ilist

}


__epm_restore_npm()
{
    local req_file="$1"

    assure_exists jq

    if [ -n "$dryrun" ] ; then
        local lt
        lt=$(mktemp) || fatal
        remove_on_exit $lt
        a= jq .dependencies <$req_file >$lt
        echo
        __epm_restore_print_comment "$req_file"
        __epm_print_npm_list "Requires:" $lt

        echo
        __epm_restore_print_comment "$req_file" " devDependencies"
        a= jq .devDependencies <$req_file >$lt
        __epm_print_npm_list "BuildRequires:" $lt
        rm -f $lt
        return
    fi

    info "Install requirements from $req_file ..."
    local lt
    lt=$(mktemp) || fatal
    remove_on_exit $lt
    a= jq .dependencies <$req_file >$lt
    ilist="$(__epm_print_npm_list "" $lt)"
    a= jq .devDependencies <$req_file >$lt
    ilist="$ilist $(__epm_print_npm_list "" $lt)"
    rm -f $lt
    docmd epm install $ilist
}

__epm_restore_perl()
{
    local req_file="$1"

    if [ -n "$dryrun" ] ; then
        local lt
        lt=$(mktemp) || fatal
        remove_on_exit $lt
        a= /usr/bin/perl $req_file PRINT_PREREQ=1 >$lt
        # all requirements will autodetected during packing, put it to the buildreq
        echo
        __epm_restore_print_comment "$req_file"
        __epm_print_perl_list "BuildRequires:" $lt
        rm -f $lt
        return
    fi

    info "Install requirements from $req_file ..."
    local lt
    lt=$(mktemp) || exit
    remove_on_exit $lt
    a= /usr/bin/perl $req_file PRINT_PREREQ=1 >$lt
    ilist="$(__epm_print_perl_list "" $lt)"
    rm -f $lt
    docmd epm install $ilist
}

__epm_print_cpanfile_specs()
{
    # $1 = cpanfile
    a= /usr/bin/perl -MModule::CPANfile -e '
        my $f = shift;
        my $prereqs = Module::CPANfile->load($f)->prereqs;
        for my $phase (qw(runtime build configure test develop)) {
            my $req = eval { $prereqs->requirements_for($phase, "requires") };
            next unless $req;
            my $h = $req->as_string_hash;          # { Mod => ">= 1.85" | "4.00" | "0" }
            for my $mod (sort keys %$h) {
                next if $mod eq "perl";
                print "$phase\t$mod\t$h->{$mod}\n";
            }
        }
    ' "$1"
}

__epm_cpanfile_spec_to_rpm()
{
    local spec="$1"
    [ -n "$spec" ] || return
    [ "$spec" = "0" ] && return

    local part saved ver
    local OLDIFS="$IFS"
    IFS=','
    for part in $spec ; do
        IFS="$OLDIFS"
        part="${part# }"; part="${part% }"
        [ -n "$part" ] || continue
        case "$part" in "!="*) continue ;; esac
        [ -n "$saved" ] && continue
        case "$part" in
            ">="*|">"*|"<="*|"<"*) saved="$part" ;;
            "=="*) ver="${part#??}"; ver="${ver# }"; saved=">= $ver" ;;
            "="*)  ver="${part#?}";  ver="${ver# }"; saved=">= $ver" ;;
            *)     saved=">= $part" ;;
        esac
    done
    IFS="$OLDIFS"
    [ -n "$saved" ] || return
    echo "$saved"
}

__epm_print_cpanfile_list()
{
    local req_file="$1"
    local phase mod spec name vspec macro
    while IFS="$(printf '\t')" read phase mod spec ; do
        case "$phase" in
            runtime) macro="Requires:" ;;
            *)       macro="BuildRequires:" ;;
        esac
        name="perl($(printf '%s' "$mod" | sed -e 's|::|/|g').pm)"
        vspec="$(__epm_cpanfile_spec_to_rpm "$spec")"
        __epm_restore_emit "$macro" "$name" "$vspec"
    done < $req_file
}

__epm_restore_cpanfile()
{
    local req_file="$1"

    # Module::CPANfile (ALT package perl-Module-CPANfile) is the canonical cpanfile parser
    if ! a= /usr/bin/perl -MModule::CPANfile -e 'exit 0' 2>/dev/null ; then
        info "Installing perl-Module-CPANfile to parse cpanfile ..."
        docmd epm install perl-Module-CPANfile || fatal "Can't install perl-Module-CPANfile"
    fi

    local lt
    lt=$(mktemp) || fatal
    remove_on_exit $lt
    __epm_print_cpanfile_specs "$req_file" >$lt

    if [ -n "$dryrun" ] ; then
        echo
        __epm_restore_print_comment "$req_file"
        __epm_print_cpanfile_list $lt
        rm -f $lt
        return
    fi

    info "Install requirements from $req_file ..."
    ilist="$(__epm_print_cpanfile_list $lt)"
    rm -f $lt
    ilist="$(estrlist list $ilist)"
    docmd epm install $ilist
}

__epm_restore_by()
{
    local req_file="$1"
    [ -n "$verbose" ] && info 'Checking for $req_file ...'
    [ -s "$req_file" ] || return
    if file $req_file | grep -q "ELF [3264]*-bit LSB executable" ; then
        assure_exists ldd-requires
        showcmd ldd-requires $req_file
        local TOINSTALL="$(a= ldd-requires $req_file | grep "^apt-get install" | sed -e "s|^apt-get install ||")"
        if [ -n "$dryrun" ] ; then
            estrlist list $TOINSTALL
            return
        fi
        [ -n "$TOINSTALL" ] || { info 'There are no missed packages is found for $req_file binary.' ; return ; }
        docmd epm install $TOINSTALL
        return
    fi

    case $req_file in
        requirements/default.txt|requirements/dev.txt|requirements/test.txt|requirements/coverage.txt)
            [ -s "$req_file" ] && __epm_restore_pip "$req_file" && return
            ;;
    esac

    case $(basename $req_file) in
        requirements.txt|dev-requirements.txt|requirements-dev.txt|requirements_dev.txt|requirements_test.txt|requirements-test.txt|test-requirements.txt|requires.txt)
            [ -s "$req_file" ] && __epm_restore_pip "$req_file"
            ;;
        setup.py|python_dependencies.py)
            [ -s "$req_file" ] && __epm_restore_setup_py "$req_file"
            ;;
        pyproject.toml)
            [ -s "$req_file" ] && __epm_restore_pyproject "$req_file"
            ;;
        package.json)
            [ -s "$req_file" ] && __epm_restore_npm "$req_file"
            ;;
        meson.build)
            [ -s "$req_file" ] && __epm_restore_meson "$req_file"
            ;;
        Makefile.PL)
            # cpanfile is the canonical modern source (Makefile.PL is often generated
            # from it); if both are present, prefer cpanfile to avoid a second, less
            # precise dependency block.
            [ -s "$(dirname "$req_file")/cpanfile" ] && return
            [ -s "$req_file" ] && __epm_restore_perl "$req_file"
            ;;
        cpanfile)
            [ -s "$req_file" ] && __epm_restore_cpanfile "$req_file"
            ;;
        *.sln|*.csproj)
            local PROJ="$(echo $req_file)"
            [ -s "$PROJ" ] && __epm_restore_nupkg "$PROJ"
            ;;
        Gemfile|package.json)
            info "$req_file support is not implemented yet"
            ;;
    esac
}

epm_restore()
{
    # Requirement files or URLs given explicitly on the command line.
    if [ $# -gt 0 ] ; then
        local arg fn
        for arg in "$@" ; do
            if is_url "$arg" ; then
                fn="$(basename "$arg")"
                #assure eget
                [ -r "$fn" ] && fatal "File $fn is already exists in $(pwd)"
                info "Downloading '$fn' from '$arg' ..."
                eget "$arg"
                [ -s "$fn" ] || fatal "Can't download $fn from '$arg'"
                __epm_restore_by "$fn"
            elif [ -s "$arg" ] ; then
                __epm_restore_by "$arg"
            else
                fatal "Can't read requirements file '$arg'"
            fi
        done
        return
    fi


    # if run with empty args — auto-search known requirement files
    local i
    for i in requirements.txt requirements/default.txt requirements_dev.txt requirements-dev.txt requirements/dev.txt dev-requirements.txt \
             requirements-test.txt requirements_test.txt requirements/test.txt test-requirements.txt requirements/coverage.txt \
             Gemfile requires.txt package.json setup.py python_dependencies.py cpanfile Makefile.PL meson.build pyproject.toml \
             *.sln *.csproj ; do
        __epm_restore_by $i
    done

    # auto-search is best-effort; ignore the status of the last glob probe
    # (otherwise 'epm restore --dry-run' with no matching *.sln/*.csproj exits 1)
    return 0
}

# File bin/epm-search:


__epm_search_output()
{
local CMD
local string="$*"
case $PMTYPE in
    apt-rpm|apt-dpkg)
        set_aptcache
        CMD="$APTCACHE search --"
        ;;
    apm-rpm)
        docmd apm system search -- $string
        return
        ;;
    aptitude-dpkg)
        CMD="aptitude search --"
        ;;
    deepsolver-rpm)
        CMD="ds-require --"
        ;;
    packagekit)
        CMD="pkcon search name"
        ;;
    urpm-rpm)
        # urpmq does not support --
        CMD="urpmq -y"
        ;;
    pkgsrc)
        CMD="pkg_info -x --"
        ;;
    pkgng)
        CMD="pkg search -i --"
        ;;
    emerge)
        CMD="emerge --search --"
        ;;
    pacman)
        CMD="pacman -Ss --"
        ;;
    aura)
        CMD="aura -As --"
        ;;
    eopkg)
        CMD="eopkg search --"
        ;;
    stplr)
        CMD="stplr search --"
        ;;
    pisi)
        CMD="pisi search --"
        ;;
    yum-rpm)
        CMD="yum search"
        ;;
    dnf-rpm|dnf5-rpm)
        CMD="$DNFCMD search"
        ;;
    zypper-rpm)
        CMD="zypper search -d --"
        ;;
    mpkg)
        CMD="mpkg search"
        ;;
    apk)
        CMD="apk search"
        ;;
    tce)
        CMD="tce-ab"
        ;;
    conary)
        CMD="conary repquery"
        ;;
    npackd)
        docmd npackdcl search --query="$string" --status=all
        return
        ;;
    choco)
        CMD="choco list"
        ;;
    slackpkg)
        # FIXME
        echo "Note: case sensitive search"
        if [ -n "$verbose" ] ; then
            CMD="/usr/sbin/slackpkg search"
        else
            LC_ALL=C docmd /usr/sbin/slackpkg search $string | grep " - " | sed -e 's|.* - ||g'
            return
        fi
        ;;
    opkg)
        CMD="opkg find"
        ;;
    homebrew)
        CMD="brew search"
        ;;
    guix)
        CMD="guix package -A"
        ;;
    android)
        CMD="pm list packages"
        ;;
    termux-pkg)
        CMD="pkg search"
        ;;
    aptcyg)
        CMD="apt-cyg searchall"
        ;;
    xbps)
        CMD="xbps-query -s"
        ;;
    appget|winget)
        CMD="$PMTYPE search"
        ;;
    *)
        fatal "Have no suitable search command for $PMTYPE"
        ;;
esac

LC_ALL=C docmd $CMD $string

if [ "$PMTYPE" != "stplr" ] ; then
    epm play $short --quiet --list-all | sed -e 's|^ *||g' -e 's|[[:space:]]\+| |g' -e "s|\$| (use \'epm play\' to install it)|"
fi

}


_clean_from_regexp()
{
    sed -e "s/[?\^.*]/ /g"
}

__clean_from_glob()
{
    sed -e "s/[?*].*//" -e "s/[?\^.*]/ /g"
}


__epm_search_make_grep()
{
    local i
    [ -z "$*" ] && return

    local list=
    local listN=
    for i in $@ ; do
        case "$i" in
            ~*)
                # will clean from ~ later (and have the bug here with empty arg if run with one ~ only)
                listN="$listN $i"
                ;;
            *)
                list="$list $i"
                ;;
        esac
    done

    #list=$(strip_spaces $list | sed -e "s/ /|/g")
    listN=$(strip_spaces $listN | sed -e "s/ /|/g" | sed -e "s/~//g")

    # TODO: only apt supports regexps?
    case $PMTYPE in
        apt-*)
            ;;
        *)
                list=$(echo "$list" | sed -e "s/[?\^.]/ /g")
                listN=$(echo "$listN" | sed -e "s/[?\^.]/ /g")
            ;;
    esac

    list=$(__convert_glob__to_regexp "$list")
    listN=$(__convert_glob__to_regexp "$listN")

    if [ -n "$short" ] ; then
        echon " | sed -e \"s|^[[:blank:]]*||\" -e \"s|[[:blank:]].*||\""
    fi

    [ -n "$listN" ] && echon " | grep -E -i -v -- \"$listN\""

    # FIXME: The World has not idea how to do grep both string
    # http://stackoverflow.com/questions/10110051/grep-with-two-strings-logical-and-in-regex?rq=1

    # Need only if we have more than one word (with one word we will grep for colorify)
    if [ "$(echo "$list" | wc -w)" -gt 1 ] ; then
        for i in $list ; do
            # FIXME -n on MacOS?
            echon " | grep -E -i -- \"$i\""
        done
    fi

    # FIXME: move from it
    #isatty || return

    # TODO: sorts word by length from large to short

    local COLO=""
    # rule for colorife
    for i in $list $listN; do
        [ -n "$COLO" ] && COLO="$COLO|"
        COLO="$COLO$i"
    done

    # TODO: use some colorifer instead grep (check grep adove too)
    if [ -n "$list" ] ; then
        echon " | grep -E -i $EGREPCOLOR -- \"($COLO)\""
    fi
}

__epm_search_internal()
{
    [ -n "$1" ] || fatal "Search: search argument(s) is missed"

    # it is useful for first time running
    update_repo_if_needed soft

    warmup_bases

    __epm_search_output $(get_firstarg $@) | grep "$*"
}


epm_search()
{
    [ -n "$1" ] || fatal "Search: search argument(s) is missed"

    # check backend:package syntax (snap:pkg, nix:pkg)
    if __has_backend_syntax "$@" ; then
        __process_backend_arguments __epm_search_internal "$@"
        return
    fi

    # it is useful for first time running
    update_repo_if_needed soft

    warmup_bases

    echo "$*" | grep -q "\.[*?]" && warning "Only glob symbols * and ? are supported. Don't use regexp here!"

    # FIXME: do it better
    local MGS
    MGS=$(eval __epm_search_make_grep $quoted_args)
    EXTRA_SHOWDOCMD="$MGS"
    # TODO: use search args for more optimal output
    eval "__epm_search_output \"$(eval get_firstarg $quoted_args | __clean_from_glob)\" $MGS"
}

# File bin/epm-search_file:


__alt_search_file_output()
{
    # grep only on left part (filename), then revert order and grep with color
    ercat $quiet $1 | grep -h -- ".*$2.*[[:space:]]" | sed -e "s|\(.*\)\t\(.*\)|\2: \1|g" $3
}

__alt_local_content_search()
{

    assure_alt_contents_index
    update_repo_if_needed

    if [ ! -s "$ALT_CONTENTS_INDEX_LIST" ] ; then
        fatal "There was some error in contents index retrieving. Try run 'epm update' again."
    fi

    local CI="$(ls $(cat $ALT_CONTENTS_INDEX_LIST) 2>/dev/null)"

    info "Searching for" "$1... "

    # FIXME: do it better
    local MGS
    MGS=$(eval __epm_search_make_grep $quoted_args)
    showcmd "$ cat contents_index $MGS"
    eval "__alt_search_file_output \"$CI\" \"$(eval get_firstarg $quoted_args)\" $MGS"
}

epm_search_file()
{
    local CMD
    [ -n "$pkg_filenames" ] || fatal "Search file: file name is missed"

case $BASEDISTRNAME in
    "alt")
        __alt_local_content_search $pkg_filenames
        return ;;
esac

case $PMTYPE in
    apt-dpkg|aptitude-dpkg)
        if ! is_command apt-file ; then
            assure_exists apt-file
            sudocmd apt-file update
        else
            update_repo_if_needed
        fi
        docmd apt-file search $pkg_filenames
        return ;;
    packagekit)
        CMD="pkcon search file"
        ;;
    yum-rpm)
        # TODO
        info "Search by full packages list is not implemented yet"
        CMD="yum provides"
        ;;
    dnf-rpm|dnf5-rpm)
        # TODO
        info "Search by full packages list is not implemented yet"
        CMD="$DNFCMD provides"
        ;;
    urpm-rpm)
        CMD="urpmf"
        ;;
    zypper-rpm)
        CMD="zypper search --file-list"
        ;;
    pacman)
        CMD="pkgfile -v"
        ;;
    slackpkg)
        CMD="/usr/sbin/slackpkg file-search"
        ;;
    opkg)
        CMD="opkg -A search"
        ;;
    eopkg)
        CMD="eopkg search-file"
        ;;
    pisi)
        CMD="pisi search-file"
        ;;
    xbps)
        CMD="xbps-query -Ro"
        ;;
    aptcyg)
        docmd apt-cyg searchall $(echo " $pkg_filenames" | sed -e "s| /| |g")
        return
        ;;
    *)
        fatal 'Have no suitable search file command for $PMTYPE'
        ;;
esac

docmd $CMD $pkg_filenames

}

# File bin/epm-sh-altlinux:

is_taskarg() {
    local arg
    for arg in "$@"; do
        [[ "$arg" =~ ^[[:space:]]*#?[0-9]+$ ]] && return 0
        [[ "$arg" =~ ^[0-9]+/[^/]+$ ]] && return 0
        [[ "$arg" =~ ^task/[0-9]+(/[^/]+)?$ ]] && return 0
    done
    return 1
}


is_taskurl()
{
    local pkg_urls="$1"
    [ -n "$pkg_urls" ] || return

    echo "$pkg_urls" | grep -q -E "https://packages.altlinux.org/ru/tasks/[0-9]+/*$" || \
    echo "$pkg_urls" | grep -q -E "https://git.altlinux.org/tasks/[0-9]+/*$" || \
    echo "$pkg_urls" | grep -q -E "https://git.altlinux.org/tasks/archive/done/_[0-9]+/[0-9]+/*$"
}

get_tasknumber_from_arg()
{
    local arg="$1"
    local task=""
    # strip leading spaces and #
    arg="$(echo "$arg" | sed -e 's|^ *#*||')"
    case "$arg" in
        task/*/*)
            task=$(printf "%s" "$arg" | cut -d/ -f2)
            ;;
        task/*)
            task=$(printf "%s" "$arg" | cut -d/ -f2)
            ;;
        */*)
            task=$(printf "%s" "$arg" | cut -d/ -f1)
            ;;
        *)
            task="$arg"
            ;;
    esac
    isnumber "$task" && echo "$task"
}

get_pkgname_from_taskarg()
{
    local arg="$1"
    case "$arg" in
        task/*/*)
            printf "%s" "$arg" | cut -d/ -f3
            ;;
        task/[0-9]*)
            # task/123456 - no package name
            ;;
        [0-9]*/*)
            # 123456/pkg - first part is task number
            printf "%s" "$arg" | cut -d/ -f2
            ;;
    esac
}

ALTTASKURL="http://git.altlinux.org/tasks"

get_task_state()
{
    local tn="$1"
    fetch_url "$ALTTASKURL/$tn/task/state" 2>/dev/null
}

get_task_status()
{
    local tn="$1"
    docmd eget --check-url $ALTTASKURL/$tn/plan/add-bin
}

get_task_repo()
{
    local tn="$1"
    fetch_url "$ALTTASKURL/$tn/task/repo" 2>/dev/null
}

__alt_has_vendor()
{
    grep -qs "^[[:space:]]*simple-key[[:space:]]*\"$1\"" /etc/apt/vendors.list /etc/apt/vendors.list.d/*.list
}

get_task_sign()
{
    local tn="$1"
    local branch vendor
    branch="$(get_task_repo "$tn")"
    case "$branch" in
        sisyphus)
            vendor="alt"
            ;;
        p[0-9]*)
            vendor="$branch"
            ;;
        c[0-9]*)
            vendor="updates"
            ;;
        *)
            return
            ;;
    esac
    if ! __alt_has_vendor "$vendor" ; then
        warning 'Vendor $vendor is missed in vendors.list, the signature of task $tn repo will not be checked'
        return
    fi
    echo "[$vendor]"
}

get_task_arepo_status()
{
    local tn="$1"
    docmd eget --check-url $ALTTASKURL/$tn/plan/arepo-add-x86_64-i586
}

get_task_packages_list()
{
    local tn="$1"
    local res

    res="$(fetch_url $ALTTASKURL/$tn/plan/add-bin)" || return
    echo "$res" | cut -f1-3 | grep -E "(noarch|$DISTRARCH)$" | cut -f1
}

get_task_arepo_packages_list()
{
    local tn="$1"
    local res

    res="$(fetch_url $ALTTASKURL/$tn/plan/arepo-add-x86_64-i586)" || return
    echo "$res" | cut -f1
}


get_task_packages()
{
    local arg tn
    for arg in "$@" ; do
        is_taskarg "$arg" || continue
        tn=$(get_tasknumber_from_arg "$arg")
        if ! get_task_status "$tn" ; then
            local state
            state="$(get_task_state "$tn")"
            if [ -n "$state" ] ; then
                warning 'Task $tn state is $state, packages are not yet available.'
            else
                warning 'Task $tn not found.'
            fi
            continue
        fi
        [ "$(get_task_state "$tn")" = "FAILED" ] && warning 'Task $tn state is FAILED, its packages may be broken or incomplete.'
        get_task_packages_list "$tn"
        [ "$DISTRARCH" = "x86_64" ] || continue
        get_task_arepo_status "$tn" || continue
        get_task_arepo_packages_list "$tn"
    done
}

__alt_dnf_uses_apt_sources()
{
    [ "$PMTYPE" = "dnf5-rpm" ] || return
    local conf=/etc/dnf/libdnf5-plugins/apt.conf
    grep -qsE '^[[:space:]]*enabled[[:space:]]*=[[:space:]]*(1|yes|true|on)[[:space:]]*$' $conf || return
    ! grep -qsE '^[[:space:]]*sources[[:space:]]*=[[:space:]]*(0|no|false|off)[[:space:]]*$' $conf
}

__get_yum_repos_dir()
{
    echo "${EPM_YUM_REPOS_DIR:-/etc/yum.repos.d}"
}

__get_alt_dnf_repos()
{
    local f
    for f in "$(__get_yum_repos_dir)"/*.repo ; do
        [ -r "$f" ] || continue
        awk '
            function flush() { if (url != "" && enabled) print (type == "apt-rpm" ? type : "rpm-md"), url }
            /^[[:space:]]*\[/ { flush(); url = ""; type = ""; enabled = 1; next }
            /^[[:space:]]*baseurl[[:space:]]*=/ { sub(/^[^=]*=[[:space:]]*/, ""); url = $1; next }
            /^[[:space:]]*type[[:space:]]*=/ { sub(/^[^=]*=[[:space:]]*/, ""); type = $1; next }
            /^[[:space:]]*enabled[[:space:]]*=/ { sub(/^[^=]*=[[:space:]]*/, ""); enabled = ($1 ~ /^(1|yes|true|on)$/); next }
            END { flush() }
        ' "$f"
    done
}

__alt_dnf_repo_type()
{
    if [ -n "$EPM_DNF_REPO_TYPE" ] ; then
        echo "$EPM_DNF_REPO_TYPE"
        return
    fi
    if grep -qsE '^[[:space:]]*type[[:space:]]*=[[:space:]]*apt-rpm[[:space:]]*$' "$(__get_yum_repos_dir)"/*.repo ; then
        echo "apt-rpm"
        return
    fi
    echo "rpm-md"
}

__alt_assure_downloader()
{
    is_command curl && return
    is_command wget && return
    try_assure_exists curl && return
    is_command apt-get && PMTYPE=apt-rpm try_assure_exists curl && return
    fatal 'There are no wget nor curl in the system. Install something with $ epm install curl'
}

__alt_dnf_uses_aptrpm_repos()
{
    case "$PMTYPE" in
        dnf-rpm|dnf5-rpm)
            ;;
        *)
            return 1
            ;;
    esac
    [ "$(__alt_dnf_repo_type)" = "apt-rpm" ]
}

__alt_dnf_supports_aptrpm()
{
    __alt_dnf_uses_apt_sources || __alt_dnf_uses_aptrpm_repos
}

__alt_dnf_aptrpm_vendor()
{
    local repo="$1"
    local vendor
    case "$repo" in
        sisyphus|deferred*)
            vendor="alt"
            ;;
        c[0-9]*)
            vendor="cert8"
            ;;
        *)
            vendor="$repo"
            ;;
    esac
    if ! __alt_has_vendor "$vendor" ; then
        warning 'Vendor $vendor is missed in vendors.list, the signature of $repo repo will not be checked'
        return
    fi
    echo "$vendor"
}

__alt_dnf_aptrpm_mirror()
{
    if [ -n "$EPM_DNF_APTRPM_MIRROR" ] ; then
        echo "$EPM_DNF_APTRPM_MIRROR"
        return
    fi
    local url host mirror
    if __alt_dnf_uses_apt_sources && __get_alt_mirror_baseurl "$1" 2>/dev/null ; then
        return
    fi
    for url in $(__get_alt_dnf_repos | sed -n 's|^apt-rpm ||p') ; do
        host="$(echo "$url" | sed -nE 's|^https?://([^/]+).*|\1|p')"
        [ -n "$host" ] || continue
        mirror="$(__get_alt_mirror_url_by_host "$host")"
        [ -n "$mirror" ] && echo "$mirror" && return
    done
    echo "http://ftp.basealt.ru/pub/distributions/ALTLinux"
}

__alt_deferred_dir()
{
    case "$1" in
        Deferred|deferred) echo Deferred ;;
        deferred-testing|deferred-beta) echo Deferred_BETA ;;
        deferred-unstable|deferred-devel) echo Deferred_DEVEL ;;
        *) return 1 ;;
    esac
}

__alt_deferred_dnf_id()
{
    case "$1" in
        Deferred) echo deferred ;;
        Deferred_BETA) echo deferred-beta ;;
        Deferred_DEVEL) echo deferred-devel ;;
        *) return 1 ;;
    esac
}

__alt_dnf_aptrpm_baseurl()
{
    case "$1" in
        sisyphus|Sisyphus)
            echo "$(__alt_dnf_aptrpm_mirror sisyphus)/Sisyphus"
            ;;
        deferred.org)
            echo "http://mirror.eterfund.org/pub/Etersoft/Sisyphus/Deferred"
            ;;
        deferred*)
            local dir
            dir="$(__alt_deferred_dir "$1")" || return 1
            echo "https://download.etersoft.ru/pub/Etersoft/Sisyphus/$dir"
            ;;
        p[0-9]*|c[0-9]*)
            echo "$(__alt_dnf_aptrpm_mirror "$1")/$1/branch"
            ;;
        *)
            return 1
            ;;
    esac
}

__alt_dnf_aptrpm_probe_url()
{
    local url="$1"
    local arch rd comp
    for arch in $(__alt_dnf_archlist) ; do
        eget --check-url "$url/$arch/base/" 2>/dev/null || continue
        rd="$(eget --list "$url/$arch/RPMS.*" 2>/dev/null)"
        [ -n "$rd" ] || continue
        comp="$(echo "$rd" | head -n1 | sed -e 's|/*$||' -e 's|.*\.||')"
        [ "$comp" = "*" ] && continue
        echo "$arch $comp"
    done
}

__alt_dnf_aptrpm_repo_options()
{
    local id="$1"
    echo "--repofrompath=$id,$2 --setopt=$id.type=apt-rpm --setopt=$id.apt_component=$3${4:+ --setopt=$id.apt_vendor=$4}"
}

__epm_addrepo_alt_dnf_gpgkey()
{
    local keyfile="$1"
    [ -s "$keyfile" ] && return

    local keyring=/usr/lib/alt-gpgkeys
    local vendors=/etc/apt/vendors.list.d/alt.list
    [ -d "$keyring" ] || fatal 'Missed $keyring (install alt-gpgkeys package).'
    assure_exists gpg gnupg2

    # 80EF7625 (ALT Security Team) is not in vendors list, but still signs some old Sisyphus packages
    local keys="80EF7625"
    [ -s "$vendors" ] && keys="$keys $(sed -n 's/.*Fingerprint "\([0-9A-F]*\)".*/\1/p' $vendors | sort -u)"

    local tmpfile
    tmpfile=$(mktemp) || fatal
    remove_on_exit $tmpfile
    a='' gpg --homedir $keyring --export --armor $keys >$tmpfile 2>/dev/null
    [ -s "$tmpfile" ] || fatal 'Can'\''t export ALT keys from $keyring'
    chmod 644 $tmpfile
    sudocmd mkdir -p "$(dirname "$keyfile")"
    sudocmd cp $tmpfile "$keyfile"
}

ALT_DNF_MIRROR="http://download.etersoft.ru/pub"
ALT_DNF_MIRROR_KEYURL="$ALT_DNF_MIRROR/Etersoft/RPM-GPG-KEY-etersoft-mirror-metadata"
ALT_DNF_MIRROR_KEYFPR="24F2AD07095B62CC48D5AC7C81C29C26E0056291"
ALT_DNF_MIRROR_KEYFILE="/etc/pki/rpm-gpg/RPM-GPG-KEY-etersoft-mirror-metadata"

__alt_dnf_baseurl()
{
    case "$1" in
        sisyphus|Sisyphus)
            echo "$ALT_DNF_MIRROR/ALTLinux/Sisyphus"
            ;;
        deferred.org)
            echo "http://mirror.eterfund.org/pub/Etersoft/Sisyphus/Deferred"
            ;;
        deferred*)
            local dir
            dir="$(__alt_deferred_dir "$1")" || return 1
            echo "$ALT_DNF_MIRROR/Etersoft/Sisyphus/$dir"
            ;;
        p[0-9]*|c[0-9]*)
            echo "$ALT_DNF_MIRROR/ALTLinux/$1/branch"
            ;;
        *)
            return 1
            ;;
    esac
}

__alt_dnf_archlist()
{
    echo "noarch"
    echo "$DISTRARCH"
    [ "$DISTRARCH" = "x86_64" ] && echo "x86_64-i586"
    return 0
}

__alt_dnf_installonly_opt()
{
    local cur
    cur="$(a='' $DNFCMD --dump-main-config 2>/dev/null | sed -n 's/^installonlypkgs = //p')"
    [ -n "$cur" ] || cur="kernel"
    local modules
    modules="$(estrlist union "$* $(a='' rpm -qa --qf '%{NAME}\n' 'kernel-modules-*' 2>/dev/null)")"
    [ -n "$modules" ] || return 0
    echo "--setopt=installonlypkgs=$cur,$(echo $modules | tr ' ' ',')"
}

__alt_has_installed_kernels()
{
    a='' rpm -qa 'kernel-image-*' 2>/dev/null | grep -q .
}

# File bin/epm-sh-altlinux-contents-index:


get_alt_repo_path()
{
    local DN1=$(dirname "$1")
    local DN2=$(dirname $DN1)
    local DN3=$(dirname $DN2)

    local BN0=$(basename "$1") # arch
    local BN1=$(basename $DN1) # branch/Sisyphus
    local BN2=$(basename $DN2) # p8/ALTLinux
    local BN3=$(basename $DN3) # ALTLinux/

    [ "$BN1" = "branch" ] && echo "$BN3/$BN2/$BN1/$BN0" && return
    [ "$BN1" = "Sisyphus" ] && echo "$BN2/$BN1/$BN0" && return
    # Fallback for non-standard repos: use last 4 path components
    echo "$BN3/$BN2/$BN1/$BN0"
}

get_local_alt_mirror_path()
{
    echo "$epm_cachedir/contents_index/$(get_alt_repo_path "$1")"
}

ALT_CONTENTS_INDEX_LIST=$epm_cachedir/contents_index/contents_index_list

__rsync_check()
{
    a= rsync -n "$1" >/dev/null 2>/dev/null
}

rsync_alt_contents_index()
{
    local URL="$1"
    local TD="$2"
    local res
    try_assure_exists rsync || return

    if ! __rsync_check "$URL" ; then
        warning '$URL is not accessible via rsync, skipping contents index update...'
        return 1
    fi

    # FIXME: permissions
    mkdir -p "$(dirname "$TD")"

    [ -n "$USER" ] && [ -f "$TD" ] && sudorun chown -R $USER "$TD"

    if [ -z "$quiet" ] ; then
        docmd rsync --partial --inplace $verbose $3 -a "$URL" "$TD"
    else
        a= rsync --partial --inplace $3 -a "$URL" "$TD"
    fi
    res=$?
    [ -f "$TD" ] && sudorun chmod a+rw "$TD"
    return $res
}

eget_alt_contents_index()
{
    local URL="$1"
    local TD="$2"
    local res
    [ -n "$USER" ] && [ -f $TD ] && sudorun chown -R $USER $TD
    [ -z "$quiet" ] && info "    $URL -> $TD"
    eget --timestamping --compressed -O $TD $URL
    res=$?
    [ -f "$TD" ] && sudorun chmod a+rw "$TD"
    return $res
}

get_url_to_etersoft_mirror()
{
    local REPOPATH
    local ETERSOFT_MIRROR="rsync://download.etersoft.ru/pub"
    local ALTREPO=$(get_alt_repo_path "$1")
    case "$ALTREPO" in
        ALTLinux/*|altlinux/*)
            echo "$ETERSOFT_MIRROR/$(echo "$ALTREPO" | sed -E 's@^(ALTLinux|altlinux)/@ALTLinux/contents_index/@')"
            ;;
        Etersoft/Sisyphus/Deferred/*|Etersoft/Sisyphus/Deferred_DEVEL/*|Etersoft/Sisyphus/Deferred_BETA/*)
            # Deferred repositories already publish contents_index.gz in base/.
            echo "$ETERSOFT_MIRROR/$ALTREPO"
            ;;
    esac
}

__test_contents_index_file()
{
    case "$1" in
        *.gz)
            a='' gzip -t "$1" 2>/dev/null
            ;;
        *)
            erc --quiet test "$1" >/dev/null 2>/dev/null
            ;;
    esac
}

__add_to_contents_index_list()
{
    local comment="$1"
    local file="$2"
    [ -n "$verbose" ] && info 'Put $comment -> $file'
    [ -s "$file" ] || return
    if rhas "$file" "\." && ! __test_contents_index_file "$file" ; then
        warning "Broken contents_index: $file" ; rm -f "$file" ; return 1
    fi
    echo "$file" >>$ALT_CONTENTS_INDEX_LIST
}

__add_better_to_contents_index_list()
{
    if [ -s "$2" ] && [ -s "$3" ] ; then
        [ "$2" -ot "$3" ] && __add_to_contents_index_list "$1" "$3" && return
        __add_to_contents_index_list "$1" "$2" && return
    fi
    [ -s "$2" ] && __add_to_contents_index_list "$1" "$2" && return
    [ -s "$3" ] && __add_to_contents_index_list "$1" "$3" && return
}


check_alt_contents_index()
{
    [ -f "$ALT_CONTENTS_INDEX_LIST" ]
}

assure_alt_contents_index()
{
    [ -s "$ALT_CONTENTS_INDEX_LIST" ] && return
    init_alt_contents_index
}

clean_alt_contents_index()
{
    sudocmd rm -vf "$ALT_CONTENTS_INDEX_LIST"
    sudocmd rm -rvf "$epm_cachedir/contents_index/"
}

init_alt_contents_index()
{
    info "Creating local cache for contents_index ..."
    sudocmd mkdir -p "$(dirname $ALT_CONTENTS_INDEX_LIST)"
    sudocmd chmod a+rw "$(dirname $ALT_CONTENTS_INDEX_LIST)"
    sudocmd truncate -s0 $ALT_CONTENTS_INDEX_LIST
    sudocmd chmod a+rw $ALT_CONTENTS_INDEX_LIST
    update_alt_contents_index
}

update_alt_contents_index()
{
    check_alt_contents_index || return

    truncate -s0 "$ALT_CONTENTS_INDEX_LIST"

    info "Retrieving contents_index ..."

    local URL_LIST_FILE
    URL_LIST_FILE="$(mktemp)" || return
    (quiet=1 epm_repolist) | \
        grep -v " task$" | \
        grep -E "rpm.*(ftp://|http://|https://|rsync://|file:/)" | \
        sed -e "s@.*rpm.*file:/@/@" -e "s@^.*\]@@" -e "s@^rpm *@@" > "$URL_LIST_FILE"

    while read -r line; do
        URL1=$(echo "$line" | awk '{print $1}')
        URL2=$(echo "$line" | awk '{print $2}')
        component=$(echo "$line" | awk '{print $3}')

        [ "$component" = "debuginfo" ] && continue
        URL="$URL1/$URL2"

        [ -n "$verbose" ] && info "Checking $URL ..."
        if is_abs_path "$URL" ; then
            # first check for local mirror
            local LOCALPATH="$(echo "$URL/base")"
            local LOCALPATHGZIP="$(echo "$LOCALPATH" | sed -e "s|/ALTLinux/|/ALTLinux/contents_index/|")"
            __add_better_to_contents_index_list "$URL" "$LOCALPATHGZIP/contents_index.gz" "$LOCALPATH/contents_index"
            continue
        fi

        local LOCALPATH="$(get_local_alt_mirror_path "$URL")"
        # original url, converted to rsync://
        local RSYNCURL="$(echo "$URL" | sed -e "s@\(ftp://\|http://\|https://\)@rsync://@g")" #"
        # mirrored url for contents_index.gz
        local MIRRORURL="$(get_url_to_etersoft_mirror "$RSYNCURL")"

        mkdir -p "$LOCALPATH"

        # we never had x86_64-i586 content_index, see https://bugzilla.altlinux.org/52908
        rhas "$URL" "x86_64-i586" && continue

        # 1. check contents_index.gz via rsync from RSYNCURL
        [ -n "$verbose" ] && info "1.    Local: $LOCALPATH  Remote: $RSYNCURL"

        # don't access via rsync to uknown repos
        if false && [ -n "$RSYNCURL" ] ; then
            if rsync_alt_contents_index "$RSYNCURL/base/contents_index.gz" "$LOCALPATH/contents_index.gz" ; then
                __add_to_contents_index_list "$RSYNCURL" "$LOCALPATH/contents_index.gz"
                continue
            fi
        fi

        # 2. check contents_index.gz via rsync from REMOTEURL
        [ -n "$verbose" ] && info "2.    Local: $LOCALPATH  Remote: $MIRRORURL"
        if [ -n "$MIRRORURL" ] ; then
            [ -n "$verbose" ] && info "Note: Can't retrieve $RSYNCURL/base/contents_index.gz, fallback to $MIRRORURL/base/contents_index.gz"
            if rsync_alt_contents_index "$MIRRORURL/base/contents_index.gz" "$LOCALPATH/contents_index.gz" ; then
                __add_to_contents_index_list "$MIRRORURL" "$LOCALPATH/contents_index.gz"
                continue
            fi
            # the same compressed index via https (rsync can be blocked or fail occasionally)
            local HTTPSMIRRORURL="$(echo "$MIRRORURL" | sed -e "s|^rsync://|https://|")"
            if eget_alt_contents_index "$HTTPSMIRRORURL/base/contents_index.gz" "$LOCALPATH/contents_index.gz" ; then
                __add_to_contents_index_list "$HTTPSMIRRORURL" "$LOCALPATH/contents_index.gz"
                continue
            fi
        fi

        if rhas "$URL" "archive/" ; then
            info "Skipping contents_index for archive from $URL"
            continue
        fi

        # TODO: add timestamping to eget and use it
        # 3. check contents_index via eget from RSYNCURL
        [ -n "$verbose" ] && info "Note: Can't retrieve $MIRRORURL/base/contents_index.gz, fallback to $URL/base/contents_index"
        if eget --check-url $URL/base/contents_index.gz ; then
            if eget_alt_contents_index $URL/base/contents_index.gz $LOCALPATH/contents_index.gz ; then
                __add_to_contents_index_list "$URL" "$LOCALPATH/contents_index.gz"
                continue
            fi
        fi

        # 4. check contents_index via eget from REMOTEURL
        if eget --check-url $URL/base/contents_index ; then
            if eget_alt_contents_index $URL/base/contents_index $LOCALPATH/contents_index ; then
                __add_to_contents_index_list "$URL" "$LOCALPATH/contents_index"
                continue
            fi
        fi

        #warning "Can't download contents_index from $URL/base"

    done < "$URL_LIST_FILE"
    rm -f "$URL_LIST_FILE"
}

# File bin/epm-sh-altlinux-kernel:






__ak_is_dnf()
{
    [ "$PMTYPE" = "dnf-rpm" ] || [ "$PMTYPE" = "dnf5-rpm" ]
}

__ak_apt_parse_version()
{
    local v="$1" bt=''
    case "$v" in
        *@*)
            bt="${v##*@}"
            v="${v%@*}"
            ;;
    esac
    # strip epoch and disttag
    echo "$v" | grep -q -E '^[0-9]+:' && v="${v#*:}"
    v="${v%%:*}"
    echo "$v $bt"
}

__ak_setup_apt_cache()
{
    __ak_is_dnf || set_aptcache --tmpcache
}

__ak_apt_cache()
{
    a='' ${APTCACHE:-apt-cache} $__EPM_APT_REPO_OPTIONS "$@"
}

__ak_repo_ids_name=''
__ak_repo_ids=''

__ak_remember_repo_ids()
{
    __ak_is_dnf && return 0
    __ak_repo_ids_name=''
    __ak_repo_ids="$(__ak_apt_repo_ids "$1")"
    __ak_repo_ids_name="$1"
}

__ak_apt_repo_ids()
{
    local id
    if [ -n "$__ak_repo_ids_name" ] && [ "$1" = "$__ak_repo_ids_name" ] ; then
        [ -z "$__ak_repo_ids" ] || echo "$__ak_repo_ids"
        return 0
    fi
    __ak_apt_cache pkgnames "$1#" 2>/dev/null | while read -r id ; do
        __ak_apt_cache policy "$id" 2>/dev/null | grep -q -w 'pkglist$' && echo "$id"
    done
}

__ak_repo_versions()
{
    if __ak_is_dnf ; then
        a='' $DNFCMD -q repoquery --qf '%{version}-%{release} %{buildtime}\n' "$1" 2>/dev/null
        return
    fi
    local id
    for id in $(__ak_apt_repo_ids "$1") ; do
        __ak_apt_parse_version "${id#*#}"
    done
}

__ak_repo_kernels()
{
    if __ak_is_dnf ; then
        a='' $DNFCMD -q repoquery --qf '%{name} %{version}-%{release} %{buildtime}\n' 'kernel-image-*' 2>/dev/null | grep -v -- "-debuginfo "
        return
    fi
    local name id
    for name in $(__ak_apt_cache pkgnames 'kernel-image-' 2>/dev/null | grep '#' | grep -v -- '-debuginfo#' | sed -e 's|#.*||' | sort -u) ; do
        for id in $(__ak_apt_repo_ids "$name") ; do
            echo "$name $(__ak_apt_parse_version "${id#*#}")"
        done
    done
}

__ak_repo_modules()
{
    local flavour="$1" version="$2"
    if __ak_is_dnf ; then
        a='' $DNFCMD -q repoquery --qf '%{name} %{version}-%{release}\n' --whatrequires "kernel-image-$flavour-$version" 2>/dev/null | grep "^kernel-modules-.*-$flavour " | sort -u
        return
    fi
    local id
    id="$(__ak_apt_repo_ids "kernel-image-$flavour" | while read -r id ; do
        [ "$(__ak_apt_parse_version "${id#*#}" | cut -d' ' -f1)" = "$version" ] && echo "$id"
    done | head -n1)"
    [ -n "$id" ] || return 0
    __ak_apt_cache whatdepends "$id" 2>/dev/null | grep "kernel-modules-.*-$flavour#" | \
        sed -e 's|-[^-]*-[^-]*$||' -e 's|^ *||' | sort -u | while read -r id ; do
            echo "${id%%#*} $(__ak_apt_parse_version "${id#*#}" | cut -d' ' -f1)"
    done
}

__ak_install()
{
    local yes=''
    [ -n "$non_interactive" ] || [ -n "$force" ] && yes='-y'
    if __ak_is_dnf ; then
        local i modules=''
        for i in "$@" ; do
            case "$i" in
                kernel-modules-*)
                    modules="$modules ${i%%=*}"
                    ;;
            esac
        done
        sudocmd_dnf $yes $(subst_option download_only --downloadonly) $(__alt_dnf_installonly_opt $modules) install $(echo "$*" | exp_with_rpm_version)
        return
    fi
    sudocmd apt-get $__EPM_APT_REPO_OPTIONS install -o APT::Install::Virtual=true $yes $reinstall $(subst_option dryrun --simulate) $(subst_option download_only -d) "$@"
}

__ak_remove()
{
    local yes=''
    [ -n "$non_interactive" ] || [ -n "$force" ] && yes='-y'
    if __ak_is_dnf ; then
        # dnf removes kernel modules for removed kernels as dependent packages
        sudocmd_dnf $yes remove $(echo "$*" | exp_with_rpm_version)
        return
    fi
    sudocmd apt-get $yes $(subst_option dryrun --simulate) remove "$@"
}



__ak_uname_r()
{
    a='' uname -r
}

__ak_flavour_from_release()
{
    local f="${1#*-}"
    echo "${f%-*}"
}

__ak_version_from_release()
{
    local ver="${1%%-*}" rel="${1##*-}"
    echo "$ver-$rel"
}

__ak_evrdtcmp()
{
    local v
    v="$(a='' rpmevrcmp "$1" "$3")"
    if [ "$v" = "0" ] && [ -n "$2" ] && [ -n "$4" ] ; then
        [ "$2" -gt "$4" ] 2>/dev/null && v=1
        [ "$2" -lt "$4" ] 2>/dev/null && v=-1
    fi
    echo "$v"
}

__ak_version_le()
{
    [ "$(__ak_evrdtcmp "$1" '' "$2" '')" -le 0 ]
}

__ak_max_line()
{
    local max='' maxv='' maxbt='' line v bt rest
    while read -r v bt rest ; do
        [ -n "$v" ] || continue
        if [ -z "$maxv" ] || [ "$(__ak_evrdtcmp "$v" "$bt" "$maxv" "$maxbt")" -gt 0 ] ; then
            maxv="$v"
            maxbt="$bt"
            max="$(echo "$v $bt $rest" | sed -e 's| *$||')"
        fi
    done
    [ -n "$max" ] && echo "$max"
    return 0
}

__ak_sort_versions_desc()
{
    local lines max
    lines="$(cat | grep -v '^ *$')"
    while [ -n "$lines" ] ; do
        max="$(echo "$lines" | __ak_max_line)"
        echo "$max"
        lines="$(echo "$lines" | awk -v m="$max" '!done && $0 == m { done = 1 ; next } { print }')"
    done
}

__ak_pkg_version()
{
    if __ak_repo_versions "$1" | grep -q "^$2 " ; then
        echo "$1=$2"
    else
        echo "$1"
    fi
}

__ak_max_version()
{
    __ak_max_line
}

__ak_installed_modules()
{
    a='' rpm -qa --qf '[%{NAME} %{REQUIRENAME} %{REQUIREVERSION}\n]' "kernel-modules-*-$1" 2>/dev/null | \
        awk -v k="kernel-image-$1" -v v="$2" '{ sub(/^[0-9]+:/, "", $3) } v == "" || ($2 == k && ($3 == v || index($3, v ":") == 1)) { print $1 }' | \
        sed -e "s|^kernel-modules-||" -e "s|-$1\$||" | sort -u
}

__ak_next_flavours()
{
    local cutoff="${1:-0.0}" mainline="$2"
    __ak_repo_kernels | sed -e 's|^kernel-image-||' | grep -E '^(std-def|un-def|[0-9]+\.[0-9]+) ' | \
        { if [ -n "$mainline" ] ; then cat ; else grep -v -E ' [^ ]*\brc[0-9]' ; fi ; } | \
        while read -r flavour version bt ; do
            __ak_version_le "$cutoff" "$version" && echo "$version $bt $flavour"
        done | __ak_sort_versions_desc | cut -d' ' -f3 | awk '!seen[$0]++'
}

__ak_x11_setup_drv()
{
    [ -x /usr/bin/Xorg ] || return 0
    echo "$*" | grep -q -E "drm|fglrx|nvidia" || return 0
    [ -x /usr/bin/x11setupdrv ] && sudocmd /usr/bin/x11setupdrv
    if [ -x /usr/sbin/x11presetdrv ] ; then
        sudocmd /usr/sbin/x11presetdrv
    else
        message "You might need to run x11presetdrv: video drivers updated but /usr/sbin/x11presetdrv is missing"
    fi
    sudocmd ldconfig
}

__ak_list_kernels()
{
    local kernel_flavour="$1"
    local uname_r rflv def now
    uname_r="$(__ak_uname_r)"
    rflv="${kernel_flavour:-$(__ak_flavour_from_release "$uname_r")}"
    def="$(readlink /boot/vmlinuz 2>/dev/null)"
    def="${def#vmlinuz-}"
    now="$(date +%s)"

    local repo installed
    repo="$(__ak_repo_kernels | grep "^kernel-image-${kernel_flavour}")"
    installed="$(a='' rpm -qa --qf '%{NAME} %{VERSION}-%{RELEASE} %{BUILDTIME}\n' "kernel-image-${kernel_flavour}*" 2>/dev/null | grep -v -- "-debuginfo ")"
    [ -n "$kernel_flavour" ] && installed="$(echo "$installed" | grep "^kernel-image-$kernel_flavour ")"

    message 'List of available kernels:'
    local files
    files="$(a='' rpm -qa --qf '[%{NAME}\t%{FILENAMES}\n]' 'kernel-*' 2>/dev/null)"

    local count=0 pkg version bt flv kver mark addons
    while read -r pkg version bt ; do
        [ -n "$pkg" ] || continue
        flv="${pkg#kernel-image-}"
        kver="${version%-*}-$flv-${version##*-}"
        mark="   "
        echo "$repo" | grep -q "^$pkg $version " && mark="  *"
        if [ -n "$bt" ] && [ "$bt" -gt 0 ] 2>/dev/null ; then
            printf "%s %7s %s" "$mark" "($(( (now - bt) / 86400 )) d)" "$pkg-$version"
        else
            printf "%s %7s %s" "$mark" "?" "$pkg-$version"
        fi
        if a='' rpm -q "$pkg-$version" >/dev/null 2>&1 ; then
            [ "$def" = "$kver" ] && printf ' [default]' || printf ' [installed]'
        elif [ "$mark" = "  *" ] && [ "$rflv" = "$flv" ] ; then
            printf ' <--- upgrade'
        fi
        [ "$uname_r" = "$kver" ] && printf ' RUNNING'
        addons="$(echo "$files" | grep -e "/lib/modules/$kver/" -e "	/usr/include/linux-${version%-*}-$flv\$" | cut -f1 | sort -u | \
            grep -v "^$pkg\$" | sed -e "s|^kernel-modules-||" -e "s|^kernel-||" -e "s|-$flv\$||" | xargs)"
        [ -n "$addons" ] && printf ' | %s' "$addons"
        echo
        count=$((count + 1))
    done <<EOF
$( { echo "$repo" ; echo "$installed" ; } | sort -u -k1,2 | awk '{ print $2, $3, $1 }' | __ak_sort_versions_desc | awk '{ print $3, $1, $2 }' | tac)
EOF
    if [ "$count" -eq 0 ] ; then
        message "Nothing found."
    else
        message "[*] Latest available in repo. (d) Package age in days."
    fi
}

__ak_parse_release()
{
    local r="$1" ver flv rel
    r="${r#kernel-image-}"
    if echo "$r" | grep -q -E '^[0-9]+\.[0-9]+[-=#][0-9:]+\.[0-9]+\.[0-9.]+-[^-]+$' ; then
        # package format with x.y flavour: 6.18-6.18.44-alt1
        flv="${r%%[-=#]*}"
        rel="${r#"$flv"[-=#]}"
        ak_release="${rel#*:}"
    elif echo "$r" | grep -q -E '^[0-9]+\.[0-9.]+-.*-[^-]+$' ; then
        # uname -r compatible format
        ver="${r%%-*}"
        rel="${r##*-}"
        flv="${r#"$ver"-}"
        flv="${flv%-"$rel"}"
        ak_release="$ver-$rel"
    elif echo "$r" | grep -q -E '^(kernel-image-)?.*[-=#][0-9:]+\.[0-9.]+-[^-]+$' ; then
        # package format
        ver="${r#kernel-image-}"
        flv="${ver%[-=#]*-*}"
        rel="${ver#"$flv"[-=#]}"
        ak_release="${rel#*:}"
    else
        ak_release="$r"
        return 0
    fi
    if [ -n "$ak_flavour" ] && [ "$ak_flavour" != "$flv" ] ; then
        fatal 'Kernel flavour from -t $ak_flavour does not match flavour from -r ($flv).'
    fi
    ak_flavour="$flv"
    ak_user_flavour="-r"
}

epm_alt_update_kernel_help()
{
    message 'epm update-kernel - install the latest kernel and external modules (the same as update-kernel)
Usage: epm update-kernel [options]

Options:
  -l, --list           list available kernels
  -a, --all            select all available kernel modules to install
  -i, --interactive    interactive modules selection (via fzf)
  -H, --headers        add kernel headers to install
  --debuginfo          add debuginfo package to install
  --fw, --firmware     add firmware packages to install
  -A modulename        include (add) external module (by a short name)
  -D modulename        exclude (del) external module from install
  -f, -y, --force      force kernel upgrade
  -t, --type           select desired kernel flavour (6.12, std-def, etc),
                       by default it is the same as the booted kernel,
                       latest selects the newest flavour, mainline also allows -rc kernels
  -r, --release        desired kernel release for the current or specified flavour
                       (alt1, 6.12.10-alt1, 6.12.10-6.12-alt1, kernel-image-6.12-6.12.10-alt1)
  -u, --update         update package database before
  -n, --dry-run        simulate install
  -d, --download-only  download packages, but do not install
  --no-kernel          exclude the kernel-image from install
  --set-default KERNEL make the installed kernel default for boot (flavour for its latest kernel,
                       6.12.10-6.12-alt1 or kernel-image-6.12-6.12.10-alt1)

Run epm remove-old-kernels to uninstall unused kernels.
'
}

epm_alt_update_kernel()
{
    local ak_flavour='' ak_release='' ak_user_flavour=''
    local all='' list='' headers='' debuginfo='' firmware='' nokernel='' update=''
    local addmodules='' delmodules='' set_default='' opt
    local interactive_select=''
    while [ -n "$1" ] ; do
        opt="$1"
        case "$opt" in
            -t|--type)
                ak_flavour="$2"
                ak_user_flavour="-t"
                shift
                ;;
            -r|--release)
                local release_arg="$2"
                shift
                ;;
            -a|--all)
                all=1
                ;;
            -l|--list)
                list=1
                ;;
            -i|--interactive)
                interactive_select=1
                ;;
            -A|--add)
                addmodules="$addmodules $2"
                shift
                ;;
            -D|--del)
                delmodules="$delmodules $2"
                shift
                ;;
            -H|--headers)
                headers=1
                ;;
            --fw|--firmware)
                firmware=1
                ;;
            --debuginfo)
                debuginfo=1
                ;;
            --no-kernel)
                nokernel=1
                ;;
            --set-default)
                set_default="$2"
                [ -n "$set_default" ] || fatal 'Kernel is not specified for --set-default'
                shift
                ;;
            -u|--update)
                update=1
                ;;
            -h|--help)
                epm_alt_update_kernel_help
                return
                ;;
            -d|--download-only)
                download_only="--download-only"
                ;;
            -n|--dry-run)
                dryrun="--dry-run"
                ;;
            -f|-y|--force)
                force="--force"
                ;;
            --reinstall)
                reinstall="--reinstall"
                ;;
            -v|--verbose)
                verbose="--verbose"
                ;;
            *)
                fatal 'Unknown option $opt for update-kernel'
                ;;
        esac
        shift
    done
    [ -n "$release_arg" ] && __ak_parse_release "$release_arg"
    __ak_setup_apt_cache

    if [ -n "$set_default" ] ; then
        __ak_set_default_kernel "$set_default"
        return
    fi

    if [ -n "$update" ] ; then
        docmd epm update || return
    else
        epm --quiet repo status >/dev/null 2>&1 || warning "Your package database is not up to date. Run # epm update"
    fi

    local uname_r current_flavour
    uname_r="$(__ak_uname_r)"
    if [ -n "$UPDATE_KERNEL_SYS_FLAVOUR" ] ; then
        current_flavour="$UPDATE_KERNEL_SYS_FLAVOUR"
    else
        current_flavour="$(__ak_flavour_from_release "$uname_r")"
    fi

    # mainline is latest with -rc kernels
    local mainline=''
    if [ "$ak_flavour" = "mainline" ] ; then
        mainline=1
        ak_flavour=latest
    fi
    if [ "$ak_flavour" = "latest" ] ; then
        ak_flavour="$(__ak_next_flavours "" "$mainline" | head -n1)"
        [ -n "$ak_flavour" ] || fatal "Latest flavour not found."
        info 'Currently available latest flavour is $ak_flavour'
    fi

    if [ -n "$list" ] ; then
        __ak_list_kernels "$ak_flavour"
        return
    fi

    local current_kernel_package
    current_kernel_package="$(a='' rpm -qf --qf '%{NAME}-%{VERSION}-%{RELEASE}\n' "/boot/vmlinuz-$uname_r" 2>/dev/null)" || current_kernel_package=''
    if [ -n "$current_kernel_package" ] ; then
        info 'Running kernel: $current_kernel_package'
    else
        info 'Running kernel: $uname_r is not from package'
    fi

    local kernel_flavour="${ak_flavour:-$current_flavour}"

    # get available kernels, switch to the next flavour if the current one is not available
    local kernels
    __ak_remember_repo_ids "kernel-image-$kernel_flavour"
    kernels="$(__ak_repo_versions "kernel-image-$kernel_flavour")"
    if [ -z "$kernels" ] ; then
        info 'There are no available kernels with flavour $kernel_flavour'
        [ -z "$ak_user_flavour" ] || fatal 'Remove $ak_user_flavour to attempt an automatic upgrade.'
        # compare kernel versions only: 6.6.58-un-def-alt1 is newer than 6.6.58-alt1 for rpm (ALT bug 51945)
        local current_kver
        current_kver="$(__ak_version_from_release "$uname_r")"
        echo "$kernel_flavour" | grep -q -E '^[0-9]+\.[0-9]+$' && current_kver="$kernel_flavour"
        info 'Searching for a newer flavour (>= $current_kver) ...'
        kernel_flavour="$(__ak_next_flavours "$current_kver" | tail -n1)"
        [ -n "$kernel_flavour" ] || fatal "No newer flavours found. Use -t to select another flavour."
        info 'Upgrade to the next available flavour $kernel_flavour'
        __ak_remember_repo_ids "kernel-image-$kernel_flavour"
        kernels="$(__ak_repo_versions "kernel-image-$kernel_flavour")"
    fi

    if [ -n "$ak_release" ] ; then
        kernels="$(echo "$kernels" | while read -r version bt ; do
            [ "$version" = "$ak_release" ] || [ "${version#*-}" = "$ak_release" ] && echo "$version $bt"
        done)"
        [ -n "$kernels" ] || fatal 'There are no available $kernel_flavour kernels with package release $ak_release'
    fi

    local kmax kmaxver kmaxbt
    kmax="$(echo "$kernels" | __ak_max_version)"
    kmaxver="${kmax% *}"
    kmaxbt="${kmax#* }"
    [ -n "$kmaxver" ] || fatal "Requested kernel not found."

    if a='' rpm -q "kernel-image-$kernel_flavour-$kmaxver" >/dev/null 2>&1 ; then
        info 'Latest available kernel kernel-image-$kernel_flavour-$kmaxver is already installed on your system.'
    else
        info 'Latest available kernel is kernel-image-$kernel_flavour-$kmaxver'
    fi
    if [ -n "$kmaxbt" ] && [ "$kmaxbt" != "$kmaxver" ] ; then
        local mons=$(( ($(date +%s) - kmaxbt) / 2592000 ))
        [ "$mons" -gt 0 ] && warning 'Selected kernel is $mons months old.'
    fi

    local extra=''
    # add headers
    if [ -n "$headers" ] || a='' rpm -q kernel-headers-common >/dev/null 2>&1 ; then
        extra="$extra $(__ak_pkg_version "kernel-headers-$kernel_flavour" "$kmaxver")"
    fi
    # install kernel-headers-modules if there is DKMS because it may need it at once
    if [ -n "$headers" ] || a='' rpm -q "kernel-headers-modules-$current_flavour" >/dev/null 2>&1 || \
       a='' rpm -q "kernel-headers-modules-$kernel_flavour" >/dev/null 2>&1 || is_command dkms ; then
        extra="$extra $(__ak_pkg_version "kernel-headers-modules-$kernel_flavour" "$kmaxver")"
    fi
    if [ -n "$debuginfo" ] ; then
        if [ -n "$(__ak_repo_versions "kernel-image-$kernel_flavour-debuginfo" | grep "^$kmaxver ")" ] ; then
            extra="$extra kernel-image-$kernel_flavour-debuginfo=$kmaxver"
        else
            warning "Debuginfo package not found for the new kernel."
        fi
    fi
    if [ -n "$firmware" ] ; then
        extra="$extra $(a='' rpm -qa --qf '%{NAME}\n' 'firmware-*' VENDOR='ALT Linux Team' 2>/dev/null | xargs)"
        a='' rpm -q firmware-linux >/dev/null 2>&1 || extra="$extra firmware-linux"
    fi

    # available external modules for the target kernel ("name version")
    local allmodules allnames
    allmodules="$(__ak_repo_modules "$kernel_flavour" "$kmaxver")"
    allnames="$(echo "$allmodules" | cut -d' ' -f1 | sed -e "s|^kernel-modules-||" -e "s|-$kernel_flavour\$||" | grep -v -- "-debuginfo\$" | sort -u)"
    local num_modules
    num_modules="$(echo $allnames | wc -w)"
    info 'Kernel $kernel_flavour version $kmaxver has $num_modules external modules.'

    if [ -n "$delmodules" ] ; then
        local missed
        missed="$(estrlist exclude "$allnames" "$delmodules")"
        [ -n "$missed" ] && warning 'Modules requested for exclusion but not found:' $missed
        allnames="$(estrlist exclude "$delmodules" "$allnames")"
    fi

    # modules installed for the booted kernel, not for older kernels of the flavour (ALT bug 29408)
    local booted_modules
    booted_modules="$(__ak_installed_modules "$current_flavour" "$(__ak_version_from_release "$uname_r")")"

    # check if selected kernel has all external modules installed for the booted kernel
    local lost
    lost="$(estrlist exclude "$allnames" "$booted_modules")"
    lost="$(estrlist exclude "$delmodules" "$lost")"
    if [ -n "$lost" ] ; then
        warning 'Selected kernel does not have the following external module(s) which you have installed for your booted $current_flavour kernel:' $lost
        warning "Do not answer yes if these modules are important for your system."
    fi

    # select modules: all, user selected, installed for booted or target flavour
    local selected
    if [ -n "$all" ] ; then
        selected="$allnames"
    else
        # all modules of another flavour we switch to (we can't boot it to update)
        local flavour_modules=''
        [ "$kernel_flavour" = "$current_flavour" ] || flavour_modules="$(__ak_installed_modules "$kernel_flavour")"
        selected="$(estrlist union "$flavour_modules $booted_modules $addmodules")"
        if [ -n "$interactive_select" ] ; then
            assure_exists fzf
            local chosen
            chosen="$(echo "$allnames" | a='' fzf -m --prompt="Select modules (Tab to mark)> " --header="Kernel $kernel_flavour $kmaxver external modules")"
            selected="$(estrlist union "$selected $chosen")"
        fi
        local missed
        missed="$(estrlist exclude "$allnames" "$addmodules")"
        [ -n "$missed" ] && warning 'Modules requested for install but not found:' $missed
        selected="$(estrlist intersection "$selected" "$allnames")"
    fi

    local modules='' m mv
    for m in $selected ; do
        mv="$(echo "$allmodules" | grep "^kernel-modules-$m-$kernel_flavour " | cut -d' ' -f2 | __ak_max_line)"
        [ -n "$mv" ] && modules="$modules kernel-modules-$m-$kernel_flavour=$mv"
    done
    [ -n "$selected" ] && info 'The following extra modules will be installed:' $selected

    local kernel_to_install=''
    [ -n "$nokernel" ] || kernel_to_install="kernel-image-$kernel_flavour=$kmaxver"

    # do we need to work?
    local needwork="$force$reinstall" i
    if [ -z "$needwork" ] ; then
        for i in $kernel_to_install $modules $extra ; do
            a='' rpm -q "$(echo "$i" | exp_with_rpm_version)" >/dev/null 2>&1 || needwork=1
        done
    fi
    if [ -z "$needwork" ] ; then
        message "Everything is already installed, thus no upgrade is possible. Use -f to force install."
        return 0
    fi

    __ak_install $kernel_to_install $modules $extra || fatal 'Failed to install kernel $kernel_flavour-$kmaxver packages'
    [ -n "$dryrun" ] || [ -n "$download_only" ] && return 0
    [ -n "$kernel_to_install" ] && { __ak_check_initrd "kernel-image-$kernel_flavour-$kmaxver" || return ; }
    sync
    __ak_x11_setup_drv $selected
}

__ak_initrd_trigger_works()
{
    [ -d /proc/sys ] && [ -d /sys/class ] && [ -x /sbin/installkernel ]
}

__ak_initrd_exists()
{
    if [ -x "$1" ] ; then
        [ -s "$1/initrd-$2.img" ]
    else
        sudorun test -s "$1/initrd-$2.img"
    fi
}

__ak_check_initrd()
{
    local kpkg="$1" vmlinuz kr
    local bootdir="${EPM_BOOT_DIR:-/boot}" installkernel="${EPM_INSTALLKERNEL:-/sbin/installkernel}"
    __ak_initrd_trigger_works || return 0
    vmlinuz="$(a='' rpm -ql "$kpkg" 2>/dev/null | grep -m1 '^/boot/vmlinuz-')" || return 0
    kr="${vmlinuz#/boot/vmlinuz-}"
    __ak_initrd_exists "$bootdir" "$kr" && return 0
    warning 'initrd $bootdir/initrd-$kr.img for the new kernel $kpkg is missing, trying to create it again.'
    sudocmd "$installkernel" "$kr" && __ak_initrd_exists "$bootdir" "$kr" && return 0
    warning 'initrd $bootdir/initrd-$kr.img for the new kernel $kpkg was not created (see make-initrd errors above).'
    warning 'Do not reboot: the boot menu entry for the new kernel has no initrd.'
    info 'Fix the errors and run # /sbin/installkernel $kr (or remove the kernel: # epm remove $kpkg)'
    return 1
}

__ak_installed_kernels()
{
    a='' rpm -qa --qf '%{NAME} %{VERSION}-%{RELEASE} %{BUILDTIME}\n' 'kernel-image-*' 2>/dev/null | grep -v -- "-debuginfo " | sed -e 's|^kernel-image-||'
}

__ak_resolve_installed_kernel()
{
    local k="$1" mode="$2" installed ver ak_flavour='' ak_release='' ak_user_flavour=''
    installed="$(cat)"
    if [ "$mode" != "release" ] && echo "$installed" | grep -q "^${k#kernel-image-} " ; then
        ak_flavour="${k#kernel-image-}"
        ver="$(echo "$installed" | grep "^$ak_flavour " | cut -d' ' -f2,3 | __ak_max_line | cut -d' ' -f1)"
        echo "$ak_flavour $ver"
        return
    fi
    # strip arch from rpm -q output
    k="$(echo "$k" | sed -E -e 's/\.(x86_64|i586|aarch64|armh|ppc64le|riscv64|loongarch64|e2k(v[0-9]+)?|noarch)$//')"
    __ak_parse_release "$k"
    [ -n "$ak_flavour" ] || fatal 'Kernel $k is not installed. Use an installed flavour or kernel-image-FLAVOUR-VERSION-RELEASE format.'
    echo "$installed" | grep -q "^$ak_flavour $ak_release\( \|\$\)" || fatal 'Kernel kernel-image-$ak_flavour-$ak_release is not installed.'
    echo "$ak_flavour $ak_release"
}

__ak_set_default_kernel()
{
    local fr kpkg vmlinuz kr saved
    local bootdir="${EPM_BOOT_DIR:-/boot}" installkernel="${EPM_INSTALLKERNEL:-/sbin/installkernel}"
    fr="$(__ak_installed_kernels | __ak_resolve_installed_kernel "$1")" || return
    kpkg="kernel-image-${fr% *}-${fr#* }"
    vmlinuz="$(a='' rpm -ql "$kpkg" 2>/dev/null | grep -m1 '^/boot/vmlinuz-')" || fatal 'Can'"'"'t find kernel image in $kpkg package.'
    kr="${vmlinuz#/boot/vmlinuz-}"
    [ -x "$installkernel" ] || fatal 'There is no $installkernel, install bootloader-utils package.'
    sudocmd "$installkernel" --keep-initrd "$kr" || fatal 'Failed to set $kpkg as default kernel.'

    # GRUB_DEFAULT=saved: the remembered entry overrides the first one
    if [ -s "$bootdir/grub/grubenv" ] && is_command grub-editenv ; then
        saved="$(a='' grub-editenv "$bootdir/grub/grubenv" list 2>/dev/null | sed -n -e 's|^saved_entry=||p')"
        case "$saved" in
            ''|0|gnulinux-simple-*)
                ;;
            *)
                info 'Resetting saved GRUB entry $saved to boot the first menu entry'
                sudocmd grub-editenv "$bootdir/grub/grubenv" unset saved_entry
                ;;
        esac
    fi
    info 'Default kernel is $kpkg ($kr).'
}

__ak_backup_kernel_release()
{
    [ -f /var/log/wtmp ] || return
    a='' last -a reboot 2>/dev/null | awk -v cur="$1" '$ 10 ~ /\+/ && $ 11 != cur {print $11; exit }'
}

epm_alt_remove_old_kernels_help()
{
    message 'epm remove-old-kernels - remove old kernels (the same as remove-old-kernels)
Usage: epm remove-old-kernels [options] [kernel...]

Options:
  -f, -y, --force   do not ask for removal confirmation
  -n, --dry-run     just simulate removal
  -t, --type        remove old kernels for the specified flavour (6.12, un-def, etc)
  -a, --all         remove old kernels for all flavours (keep latest for each one)
  -A, --purge       purge other flavours
  --no-backup       do not keep the backup kernel

Kernels can be listed as kernel-image-6.12-6.12.111-alt1 or 6.12.111-6.12-alt1 (uname -r format),
then only these kernels will be removed.

Note: currently booted and backup kernels will not be removed.
The backup kernel is the latest kernel with uptime of more than a day.
All numeric kernels (x.y) are considered to be a single flavour.
'
}

epm_alt_remove_old_kernels()
{
    local kernel_flavour='' all='' nobackup='' kernels='' opt
    while [ -n "$1" ] ; do
        opt="$1"
        case "$opt" in
            -t|--type)
                kernel_flavour="$2"
                shift
                ;;
            -a|--all)
                all=all
                ;;
            -A|--purge)
                all=purge
                ;;
            --no-backup)
                nobackup=1
                ;;
            -h|--help)
                epm_alt_remove_old_kernels_help
                return
                ;;
            -n|--dry-run)
                dryrun="--dry-run"
                ;;
            -f|-y|--force)
                force="--force"
                ;;
            -*)
                fatal 'Unknown option $opt for remove-old-kernels'
                ;;
            *)
                kernels="$kernels $opt"
                ;;
        esac
        shift
    done

    local uname_r current_kernel_package current_flavour
    uname_r="$(__ak_uname_r)"
    current_kernel_package="$(a='' rpm -qf --qf '%{NAME}-%{VERSION}-%{RELEASE}\n' "/lib/modules/$uname_r/kernel" 2>/dev/null)" || current_kernel_package=''
    current_flavour="$(__ak_flavour_from_release "$uname_r")"
    if [ -n "$current_kernel_package" ] ; then
        info 'Running kernel version: $uname_r'
    else
        info 'Running kernel version: $uname_r (package not found)'
    fi

    # installed kernels as "flavour version buildtime" lines
    local all_kernels
    all_kernels="$(__ak_installed_kernels)"

    # remove the listed kernels only (ALT bug 55852)
    if [ -n "$kernels" ] ; then
        local k fr package remove='' remove_items=''
        for k in $kernels ; do
            fr="$(echo "$all_kernels" | __ak_resolve_installed_kernel "$k" release)" || return
            package="kernel-image-${fr% *}-${fr#* }"
            [ "$package" = "$current_kernel_package" ] && fatal 'Kernel $package is currently booted, it can'"'"'t be removed.'
            remove="$remove $package"
            remove_items="$remove_items kernel-image-${fr% *}=${fr#* }"
        done
        message "Will be removing kernels:" $remove
        __ak_remove $remove_items
        return
    fi

    if [ -z "$kernel_flavour" ] && echo "$current_flavour" | grep -q -E '^[0-9]+\.[0-9]+$' ; then
        # booted into one of x.y flavours
        kernel_flavour=latest
    fi

    local flavours
    if [ -n "$all" ] ; then
        flavours="$(echo "$all_kernels" | cut -d' ' -f1 | sort -u)"
    elif [ "$kernel_flavour" = "latest" ] ; then
        flavours="$(echo "$all_kernels" | grep -v -E ' [^ ]*\brc[0-9]' | cut -d' ' -f1 | grep -E '^(std-def|un-def|[0-9]+\.[0-9]+)$' | sort -u)"
    elif [ -n "$kernel_flavour" ] ; then
        flavours="$kernel_flavour"
    else
        flavours="$current_flavour"
    fi

    local backup_package=''
    if [ -z "$nobackup" ] ; then
        local backup_release
        backup_release="$(__ak_backup_kernel_release "$uname_r")"
        if [ -n "$backup_release" ] ; then
            backup_package="$(a='' rpm -qf --qf '%{NAME}-%{VERSION}-%{RELEASE}\n' "/lib/modules/$backup_release/kernel" 2>/dev/null)" || backup_package=''
            [ -n "$backup_package" ] && info 'Previous kernel with uptime more than a day: $backup_package (backup)'
        fi
        # wtmp can be rotated or flooded by audit: keep the newest kernel except the booted one (ALT bug 53849)
        if [ -z "$backup_package" ] ; then
            backup_package="$(echo "$all_kernels" | while read -r f v bt ; do
                    [ -n "$f" ] && [ "kernel-image-$f-$v" != "$current_kernel_package" ] && echo "$v ${bt:-0} $f"
                done | __ak_max_line | awk '{print "kernel-image-" $3 "-" $1}')"
            [ -n "$backup_package" ] && warning 'Backup kernel is not determined, keep the previous kernel $backup_package.'
        fi
    fi

    # the highest numeric flavour is used for the newest kernel check
    local newest_stable_kernel='' newest_stable_flavour
    newest_stable_flavour="$(echo "$flavours" | grep -E '^[0-9]+\.[0-9]+$' | __ak_max_line)"
    [ -n "$newest_stable_flavour" ] && newest_stable_kernel="kernel-image-$newest_stable_flavour-$(echo "$all_kernels" | grep "^$newest_stable_flavour " | cut -d' ' -f2,3 | __ak_max_line | cut -d' ' -f1)"

    local flavour versions newest kernel package keep='' remove='' remove_items=''
    for flavour in $flavours ; do
        versions="$(echo "$all_kernels" | grep "^$flavour " | cut -d' ' -f2,3 | __ak_sort_versions_desc | tac | cut -d' ' -f1)"
        newest="kernel-image-$flavour-$(echo "$versions" | tail -n1)"
        echo "$flavour" | grep -q -E '^[0-9]+\.[0-9]+$' && newest="$newest_stable_kernel"
        local pkglisted=1
        [ "$all" = "purge" ] || [ -n "$(__ak_repo_versions "kernel-image-$flavour")" ] || pkglisted=''
        for kernel in $versions ; do
            package="kernel-image-$flavour-$kernel"
            if [ "$package" = "$current_kernel_package" ] || [ "$package" = "$backup_package" ] ; then
                keep="$keep $package"
            elif [ "$all" = "purge" ] && [ "$flavour" != "$kernel_flavour" ] ; then
                remove="$remove $package"
            elif [ "$all" != "purge" ] && [ -z "$pkglisted" ] ; then
                # EOL flavour
                remove="$remove $package"
            elif [ "$package" = "$newest" ] ; then
                keep="$keep $package"
            else
                remove="$remove $package"
            fi
            echo " $remove " | grep -q " $package " && remove_items="$remove_items kernel-image-$flavour=$kernel"
        done
    done

    [ -n "$keep" ] && message "Keeping kernels:" $keep
    if [ -z "$remove" ] ; then
        message "Nothing to remove."
        return 0
    fi
    message "Will be removing kernels:" $remove

    __ak_remove $remove_items
}

# File bin/epm-sh-backend:

VALID_BACKENDS="apt-rpm apt-dpkg apm-rpm stplr aptitude-dpkg deepsolver-rpm urpm-rpm packagekit pkgsrc pkgng redox-pkg emerge pacman yay aura yum-rpm dnf-rpm dnf5-rpm snappy zypper-rpm mpkg eopkg conary npackd slackpkg homebrew opkg nix apk tce guix termux-pkg aptcyg xbps appget winget"

__has_backend_syntax()
{
    [ -z "$PPARGS" ] && echo "$*" | grep -q -E '(^| )[a-z][a-z][a-z0-9-]*:'
}

__has_repo_syntax()
{
    [ -z "$PPARGS" ] && echo "$*" | grep -q -E '(^| )[a-zA-Z][a-zA-Z0-9._-]*/'
}

__get_tpmtype() {
    local arg="$1"
    local tpmtype="$(echo "$arg" | cut -d: -f1)"

    # need first three chars
    echo "$arg" | grep -q "^[a-z][a-z][a-z0-9-]*:" || return

    # aliases
    [ "$tpmtype" = "pkcon" ] && tpmtype="packagekit"
    # use same suffix as current PMTYPE for ambiguous backends
    [ "$tpmtype" = "apt" ] && tpmtype="apt-${PMTYPE#*-}"

    echo "$VALID_BACKENDS" | tr ' ' '\n' | grep -w "^$tpmtype" | head -1
}

VALID_BRANCH="p8 p9 p10 p11 Sisyphus c10f2"

__get_repo_name() {
    local arg="$1"
    local trepo="$(echo "$arg" | cut -d/ -f1)"

    # ALT Linux branches
    [ "$trepo" = "sisyphus" ] && trepo="Sisyphus"
    [ "$trepo" = "SS" ] && trepo="Sisyphus"
    [ "$trepo" = "archive" ] && repo="archive/$(echo "$arg" | cut -d/ -f2)" && name=$(echo "$arg" | cut -d/ -f3) && return

    # Fedora Copr: copr/owner/project/package
    if [ "$trepo" = "copr" ] ; then
        repo="copr/$(echo "$arg" | cut -d/ -f2)/$(echo "$arg" | cut -d/ -f3)"
        name="$(echo "$arg" | cut -d/ -f4)"
        return
    fi

    trepo="$(echo "$VALID_BRANCH" | tr ' ' '\n' | grep -w "^$trepo")"
    [ -n "$trepo" ] && repo="$trepo" && name=$(echo "$arg" | cut -d/ -f2) && return

    # Arch Linux AUR
    if [ "$(echo "$arg" | cut -d/ -f1)" = "aur" ] && [ "$PMTYPE" = "pacman" ] ; then
        repo="aur"
        name=$(echo "$arg" | cut -d/ -f2)
        return
    fi

    # Named repo in sources.list.d
    local orig_repo="$(echo "$arg" | cut -d/ -f1)"
    if __find_named_repo_file "$orig_repo" >/dev/null 2>&1 ; then
        repo="named:$orig_repo"
        name=$(echo "$arg" | cut -d/ -f2)
    fi
}

__process_backend_arguments() {
    local func="$1"
    shift
    local pmtype
    local name
    local arg
    local package_groups
    declare -A package_groups
    for arg in "$@"; do
        pmtype=$PMTYPE
        name="$arg"
        case "$arg" in
            *:*)
                local tpmtype="$(__get_tpmtype "$arg")"
                if [ -n "$tpmtype" ] ; then
                    pmtype=$tpmtype
                    # copied from distr_info
                    if [ "$pmtype" = "dnf-rpm" ] && a= dnf --version | grep -qi "dnf5" ; then
                        pmtype="dnf5-rpm"
                    fi
                    name=$(echo "$arg" | cut -d: -f2)
                fi
                ;;
        esac
        package_groups["$pmtype"]+="$name "
    done

    local dnfcmd res=0
    for pmtype in "${!package_groups[@]}"; do
        dnfcmd="$DNFCMD"
        case "$pmtype" in
            dnf5-rpm)
                dnfcmd="dnf5"
                ;;
            dnf-rpm)
                dnfcmd="dnf"
                ;;
        esac
        (PMTYPE="$pmtype" DNFCMD="$dnfcmd" PPARGS=1 $func ${package_groups[$pmtype]}) || res=$?
    done
    return $res
}

__get_alt_mirror_hosts()
{
    local f="$CONFIGDIR/mirrors-alt.list"
    [ -r "$f" ] || return 1
    # second field is the URL; strip the scheme and path, keep the host
    awk '{print $2}' "$f" | sed -nE 's|^[a-z]+://([^/]+).*|\1|p' | tr "[:upper:]" "[:lower:]"
}

__get_alt_mirror_url_by_host()
{
    local f="$CONFIGDIR/mirrors-alt.list"
    local host="$(echo "$1" | tr "[:upper:]" "[:lower:]")"
    [ -r "$f" ] || return 1
    awk -v host="$host" '{
        url=$2
        sub(/^[a-z]+:\/\//, "", url)
        sub(/\/.*/, "", url)
        if (tolower(url) == host) { print $2; exit }
    }' "$f"
}

__get_alt_mirror_baseurl()
{
    local repolo src alt_lines url host
    repolo="$(echo "${1:-}" | tr "[:upper:]" "[:lower:]")"
    src="$(__get_system_sourceslist)"
    # enabled rpm lines with http(s) URLs, preferring the ones for the requested branch
    # the branch is a path component in the DIST field (e.g. .../p10/branch/... or p10/branch/...)
    if [ -n "$repolo" ] ; then
        alt_lines="$(echo "$src" | grep -E '^[[:space:]]*rpm.*https?://' | grep -iE "(^|[ /])$repolo(/|$)" || true)"
    fi
    [ -n "$alt_lines" ] || alt_lines="$(echo "$src" | grep -E '^[[:space:]]*rpm.*https?://')"
    [ -n "$alt_lines" ] || return 1
    # take the first http(s) URL from the selected lines
    url="$(echo "$alt_lines" | sed -nE 's|.*[[:space:]](https?://[^[:space:]]*).*|\1|p' | head -1)"
    [ -n "$url" ] || return 1
    host="$(echo "$url" | sed -nE 's|^https?://([^/]+).*|\1|p' | tr "[:upper:]" "[:lower:]")"
    [ -n "$host" ] || return 1
    # reuse the mirror only if its host is one of the known ALT mirrors
    __get_alt_mirror_hosts 2>/dev/null | grep -Fxq "$host" || return 1
    local mirror_url
    mirror_url="$(__get_alt_mirror_url_by_host "$host")" || return 1
    [ -n "$mirror_url" ] || return 1
    # keep the scheme of the configured repo: apt-https may be not installed
    echo "${url%%://*}://${mirror_url#*://}"
}

__generate_alt_sourceslist()
{
    local baseurl
    local repopart
    local repolo

    if [ "$1" = "archive" ] ; then
        local archbranch="$2"
        local datestr="$3"
        repolo="$(echo "$archbranch" | tr "[:upper:]" "[:lower:]")"
        baseurl="http://ftp.altlinux.org/pub/distributions"
        repopart="archive/$repolo/date/$datestr"
    else
        local repo="$1"
        repolo="$(echo "$repo" | tr "[:upper:]" "[:lower:]")"
        # reuse the configured known mirror (URL already includes the ALTLinux path)
        baseurl="$(__get_alt_mirror_baseurl "$repo" 2>/dev/null)"
        [ -n "$baseurl" ] || baseurl="http://ftp.basealt.ru/pub/distributions/ALTLinux"
        [ "$repolo" = "sisyphus" ] && repopart="Sisyphus" || repopart="$repo/branch"
    fi

    # sign logic from __get_sign in epm-addrepo
    local sign=""
    if rhas "$repolo" "^c[0-9]" ; then
        sign="[cert8]"
    else
        [ "$repolo" = "sisyphus" ] && local signname="alt" || local signname="$repolo"
        # alt c* distr has no alt vendor
        rhas "$DISTRVERSION" "^c[0-9]" || sign="[$signname]"
    fi

    local arch
    for arch in noarch $DISTRARCH ; do
        echo "rpm $sign $baseurl $repopart/$arch classic"
    done
    case $DISTRARCH in
        x86_64)
            echo "rpm $sign $baseurl $repopart/x86_64-i586 classic"
            ;;
    esac
}

__epm_apt_cache_dir()
{
    echo "${BIGTMPDIR:-/var/tmp}/eepm/apt-cache"
}

__setup_tmp_apt_dir()
{
    __EPM_APT_TMPDIR="$(__epm_apt_cache_dir)"
    mkdir -p "$__EPM_APT_TMPDIR/lists/partial" "$__EPM_APT_TMPDIR/sourceparts"
    cat > "$__EPM_APT_TMPDIR/apt.conf" <<EOF
Dir::Etc::sourcelist "$__EPM_APT_TMPDIR/sources.list";
Dir::Etc::sourceparts "$__EPM_APT_TMPDIR/sourceparts";
Dir::State::lists "$__EPM_APT_TMPDIR/lists";
Dir::Cache::pkgcache "$__EPM_APT_TMPDIR/pkgcache.bin";
Dir::Cache::srcpkgcache "$__EPM_APT_TMPDIR/srcpkgcache.bin";
EOF
    __EPM_APT_REPO_OPTIONS="-c $__EPM_APT_TMPDIR/apt.conf"
    # symlink existing system apt lists to avoid re-downloading on update
    # (refresh: drop dangling links from a previous run, then link current files)
    find "$__EPM_APT_TMPDIR/lists/" -maxdepth 1 -type l ! -exec test -e {} \; -delete 2>/dev/null
    ln -sf /var/lib/apt/lists/*.* "$__EPM_APT_TMPDIR/lists/" 2>/dev/null
    # deb822 system sources (Debian 12+, Ubuntu 24.04+) are missed in __get_system_sourceslist output: use them as is
    find "$__EPM_APT_TMPDIR/sourceparts/" -maxdepth 1 -name "*.sources" -delete 2>/dev/null
    [ -n "$EPM_APT_SOURCES_LIST" ] && return
    local f
    for f in "${EPM_APT_SOURCES_ROOT:-}/etc/apt/sources.list.d"/*.sources ; do
        [ -s "$f" ] || continue
        ln -s "$f" "$__EPM_APT_TMPDIR/sourceparts/"
    done
}

__get_system_sourceslist()
{
    if [ -n "$EPM_APT_SOURCES_LIST" ] ; then
        cat "$EPM_APT_SOURCES_LIST" 2>/dev/null
        return
    fi
    local root="${EPM_APT_SOURCES_ROOT:-}"
    cat "$root/etc/apt/sources.list" 2>/dev/null
    local f
    for f in "$root/etc/apt/sources.list.d"/*.list ; do
        [ -s "$f" ] || continue
        cat "$f"
    done
}

__generate_task_sourceslist()
{
    local tn res=0
    for tn in "$@" ; do
        local url="https://git.altlinux.org/tasks/$tn/build/repo"
        url="$(eget --get-real-url "$url")" || { warning "Can't access task $tn repo" ; res=1 ; continue ; }
        local arch found=''
        for arch in noarch $DISTRARCH $([ "$DISTRARCH" = "x86_64" ] && echo "x86_64-i586") ; do
            eget --check-url "$url/$arch/base/" 2>/dev/null || continue
            local rd="$(eget --list "$url/$arch/RPMS.*" 2>/dev/null)"
            [ -n "$rd" ] || continue
            local comp="$(echo "$rd" | sed -e 's|/*$||' -e 's|.*\.||')"
            [ "$comp" = "*" ] && continue
            echo "rpm $url $arch $comp"
            found=1
        done
        # without the task repo apt silently takes the same named packages from the system repos
        [ -n "$found" ] || { warning 'Task $tn repo is not available.' ; res=1 ; }
    done
    return $res
}

__use_tmp_apt_for_branch()
{
    __setup_tmp_apt_dir
    __generate_alt_sourceslist "$@" > "$__EPM_APT_TMPDIR/sources.list"
    __epm_update || { warning "Failed to update package index for $1" ; return 1 ; }
}

__use_tmp_apt_for_tasks()
{
    __setup_tmp_apt_dir
    local tasklist
    tasklist="$(__generate_task_sourceslist "$@")" || return
    { __get_system_sourceslist ; echo ; echo "$tasklist" ; } > "$__EPM_APT_TMPDIR/sources.list"
    # tolerate partial failures (some system repos may have broken GPG keys etc.)
    __epm_update || warning "Some repos failed to update, but continuing anyway"
}

__find_named_repo_file()
{
    local name="$1"

    case $PMTYPE in
        dnf-*|dnf5-*|yum-*)
            local f
            for f in /etc/yum.repos.d/$name.repo /etc/yum.repos.d/alt-$name.repo ; do
                [ -s "$f" ] && echo "$f" && return
            done
            return 1
            ;;
    esac


    [ -n "$APT_SOURCES_LIST_D" ] || return 1

    local file="$APT_SOURCES_LIST_D/$name.list"
    [ -s "$file" ] && echo "$file" && return

    return 1
}

__get_named_repo_lines()
{
    local file="$1"
    # output active lines as-is
    grep "^\(rpm\|deb\)" "$file" 2>/dev/null
    # uncomment disabled lines
    grep "^#[[:space:]]*\(rpm\|deb\)" "$file" 2>/dev/null | sed 's/^#[[:space:]]*//'
}

__use_tmp_apt_with_named_repo()
{
    local name="$1"
    local file
    file="$(__find_named_repo_file "$name")" || fatal "Can't find repo '$name' in sources.list.d"
    __setup_tmp_apt_dir
    # skip duplicates: the same source twice makes apt-get update hang (downloads to the same partial file)
    { __get_system_sourceslist ; __get_named_repo_lines "$file" ; } | awk 'NF { $1=$1 ; if (!seen[$0]++) print }' > "$__EPM_APT_TMPDIR/sources.list"
    __epm_update || warning "Some repos failed to update, but continuing anyway"
}

__use_tmp_dnf_for_branch()
{
    local repo="$(echo "$1" | tr "[:upper:]" "[:lower:]")"
    local baseurl arch ids='' vendor=''
    __EPM_DNF_REPO_OPTIONS=''
    # dnf reads APT-RPM repos: use APT-RPM indexes (available on all mirrors)
    if __alt_dnf_supports_aptrpm ; then
        baseurl="$(__alt_dnf_aptrpm_baseurl "$repo")" || fatal 'Unsupported ALT repo $repo for $PMTYPE'
        vendor="$(__alt_dnf_aptrpm_vendor "$repo")"
        # the vendor key of a branch does not sign old packages: check them by all ALT keys
        local keyfile="/etc/pki/rpm-gpg/RPM-GPG-KEY-alt-$repo"
        case "$repo" in
            sisyphus|deferred*)
                keyfile="/etc/pki/rpm-gpg/RPM-GPG-KEY-alt-sisyphus"
                ;;
        esac
        __epm_addrepo_alt_dnf_gpgkey "$keyfile"
        for arch in $(__alt_dnf_archlist) ; do
            __EPM_DNF_REPO_OPTIONS="$__EPM_DNF_REPO_OPTIONS $(__alt_dnf_aptrpm_repo_options "tmp-$repo-$arch" "$baseurl/$arch" classic "$vendor") --setopt=tmp-$repo-$arch.gpgkey=file://$keyfile"
            ids="$ids${ids:+,}tmp-$repo-$arch"
        done
        __EPM_DNF_REPO_OPTIONS="$__EPM_DNF_REPO_OPTIONS --repo=$ids"
        return
    fi
    baseurl="$(__alt_dnf_baseurl "$repo")" || fatal 'Unsupported ALT repo $repo for $PMTYPE'
    for arch in $(__alt_dnf_archlist) ; do
        __EPM_DNF_REPO_OPTIONS="$__EPM_DNF_REPO_OPTIONS --repofrompath=tmp-$repo-$arch,$baseurl/$arch --setopt=tmp-$repo-$arch.gpgcheck=1"
        ids="$ids${ids:+,}tmp-$repo-$arch"
    done
    __EPM_DNF_REPO_OPTIONS="$__EPM_DNF_REPO_OPTIONS --repo=$ids"
}

__use_tmp_dnf_for_tasks()
{
    local tn url vendor arch comp
    __EPM_DNF_REPO_OPTIONS=''
    for tn in "$@" ; do
        url="$(eget --get-real-url "https://git.altlinux.org/tasks/$tn/build/repo")" || { warning "Can't access task $tn repo" ; return 1 ; }
        url="${url%/}"
        vendor="$(get_task_sign "$tn" | tr -d '[]')"
        local found=''
        while read -r arch comp ; do
            [ -n "$comp" ] || continue
            __EPM_DNF_REPO_OPTIONS="$__EPM_DNF_REPO_OPTIONS $(__alt_dnf_aptrpm_repo_options "tmp-task-$tn-$arch" "$url/$arch" "$comp" "$vendor")"
            found=1
        done <<EOF
$(__alt_dnf_aptrpm_probe_url "$url")
EOF
        # without the task repo dnf silently takes the same named packages from the system repos
        [ -n "$found" ] || { warning 'Task $tn repo is not available.' ; return 1 ; }
    done
}

__use_dnf_with_named_repo()
{
    local name="$1"
    local file
    file="$(__find_named_repo_file "$name")" || fatal "Can't find repo '$name' in /etc/yum.repos.d"
    local ids
    ids="$(sed -n 's|^\[\(.*\)\][[:space:]]*$|\1|p' "$file" | tr '\n' ',' | sed -e 's|,$||')"
    [ -n "$ids" ] || fatal "There are no repos in $file"
    __EPM_DNF_REPO_OPTIONS="--enablerepo=$ids"
}

__process_repo_arguments() {
    local func="$1"
    shift
    local repo
    local name
    local arg
    local repo_groups
    declare -A repo_groups
    for arg in "$@"; do
        repo="."
        name="$arg"
        case "$arg" in
            */*)
                __get_repo_name "$arg"
                ;;
        esac
        repo_groups["$repo"]+="$name "
    done

    local res=0
    for repo in "${!repo_groups[@]}"; do
        if [ "$repo" = '.' ] ; then
            (PPARGS=1 $func ${repo_groups[$repo]}) || res=$?
        elif [ "$repo" = 'aur' ] ; then
            # Arch Linux AUR
            (PMTYPE=aur-pacman PPARGS=1 $func ${repo_groups[$repo]}) || res=$?
        elif startwith "$repo" "copr/" ; then
            # Fedora Copr: enable repo, then install
            epm repo add "$repo"
            epm update
            (PPARGS=1 $func ${repo_groups[$repo]}) || res=$?
        elif [ "$BASEDISTRNAME" = "alt" ] && [ "$PMTYPE" != "apt-rpm" ] ; then
            case "$repo" in
                archive/*)
                    fatal 'Repo $repo is not supported for $PMTYPE on ALT'
                    ;;
                named:*)
                    __use_dnf_with_named_repo "${repo#named:}"
                    ;;
                *)
                    __use_tmp_dnf_for_branch "$repo"
                    ;;
            esac
            (PPARGS=1 $func ${repo_groups[$repo]}) || res=$?
            __EPM_DNF_REPO_OPTIONS=''
        elif startwith "$repo" "archive/" ; then
            # ALT Linux archive: archive/DATE/package -> use current branch + date
            local datestr="${repo#archive/}"
            datestr="$(echo "$datestr" | sed 's|-|/|g')"
            __use_tmp_apt_for_branch archive "$DISTRVERSION" "$datestr" || return 1
            (PPARGS=1 $func ${repo_groups[$repo]}) || res=$?
        elif startwith "$repo" "named:" ; then
            # Named repo from sources.list.d
            local reponame="${repo#named:}"
            __use_tmp_apt_with_named_repo "$reponame" || return 1
            (PPARGS=1 $func ${repo_groups[$repo]}) || res=$?
        else
            # ALT Linux: use temporary APT directory instead of modifying system repos
            __use_tmp_apt_for_branch "$repo" || return 1
            (PPARGS=1 $func ${repo_groups[$repo]}) || res=$?
        fi
    done
    return $res
}

# File bin/epm-sh-create-rpm:


__set_name_version_by_tarball()
{
    local tarname
    tarname="$(basename "$1" .tar)"
    name="$(echo "$tarname" | sed -E 's/-[0-9][^-]*$//')"
    version="$(echo "$tarname" | sed -E 's/^.*-([0-9])/\1/')"
    if [ "$name" = "$tarname" ] || [ -z "$version" ] ; then
        name="$tarname"
        version="0"
    fi
}


__set_yaml_field_if_empty()
{
    local yaml_file="$1"
    local field="$2"
    local value="$3"
    grep -q "^${field}:" "$yaml_file" && return
    echo "${field}: ${value}" >> "$yaml_file"
}


__fill_yaml_from_tarball()
{
    local yaml_file="$1"
    local tarball="$2"

    [ -e "$yaml_file" ] || touch "$yaml_file"

    local name version
    __set_name_version_by_tarball "$tarball"

    __set_yaml_field_if_empty "$yaml_file" "name" "$name"
    __set_yaml_field_if_empty "$yaml_file" "version" "$version"
    __set_yaml_field_if_empty "$yaml_file" "release" "1"
    __set_yaml_field_if_empty "$yaml_file" "license" "unknown"
    __set_yaml_field_if_empty "$yaml_file" "group" "Converted/unknown"
}


__set_name_version_by_yaml()
{
    yaml_load_vars "$1" name version
}


__generate_spec_by_yaml()
{
    local yaml_file="$1"
    local tmpbuilddir="$2"

    local name version release summary license group
    local description url upstream_file upstream_url
    local requires provides conflicts obsoletes buildarch

    yaml_load_vars "$yaml_file" name version release summary description upstream_file upstream_url url group license requires provides conflicts obsoletes buildarch

    [ -n "$summary" ] || summary="$name"

    # description
    local spec_description
    if [ -n "$description" ] ; then
        if [ -n "$upstream_file" ] || [ -n "$upstream_url" ] ; then
            [ -n "$upstream_url" ] && upstream_file="$upstream_url"
            [ -n "$upstream_file" ] || upstream_file="binary package $name"
            spec_description="$description
(Repacked from $upstream_file with EPM $(epm --short --version))"
        else
            spec_description="$description"
        fi
    else
        spec_description="$summary"
    fi

    # write spec
    local specfile="$tmpbuilddir/$name.spec"
    cat > "$specfile" <<EOF
Name: $name
Version: $version
Release: $release
Summary: $summary
License: $license
Group: $group
EOF
    [ -n "$url" ] && echo "URL: $url" >> "$specfile"
    [ -n "$buildarch" ] && echo "BuildArch: $buildarch" >> "$specfile"
    local r
    for r in $requires ; do
        echo "Requires: $r" >> "$specfile"
    done
    for r in $provides ; do
        echo "Provides: $r" >> "$specfile"
    done
    for r in $conflicts ; do
        echo "Conflicts: $r" >> "$specfile"
    done
    for r in $obsoletes ; do
        echo "Obsoletes: $r" >> "$specfile"
    done
    cat >> "$specfile" <<EOF

%define _rpmdir ../
%define _rpmfilename %%{NAME}-%%{VERSION}-%%{RELEASE}.%%{ARCH}.rpm
%define _unpackaged_files_terminate_build 0

%description
$spec_description

%files
EOF
}


__unpack_files_from_tarball()
{
    local yaml_file="$1"
    local tarball="$2"
    local tmpbuilddir="$3"

    local name version
    yaml_load_vars "$yaml_file" name version

    local buildroot="$tmpbuilddir/$name-$version"
    mkdir -p "$buildroot"

    # extract tarball directly to buildroot (resolve path first)
    # use --here to preserve internal directory structure (don't flatten single dirs)
    local abstarball
    abstarball="$(realpath "$tarball")"
    a='' erc --here -C "$buildroot" unpack "$abstarball" || fatal "Can't extract $tarball"

    # fix permissions for tarball contents
    chmod $verbose -R a+rX "$buildroot"

    # append %files list to spec
    local specfile="$tmpbuilddir/$name.spec"
    # '%' is escaped as '%%' (rpm expands macros in the file list)
    ( cd "$buildroot" && find . -mindepth 1 | sed 's|^\./|/|' | LANG=C sort | while read -r f ; do
        local ef="$f"
        case "$f" in
            *%*) ef="$(printf '%s' "$f" | sed -e 's|%|%%|g')" ;;
        esac
        if [ -d "$buildroot$f" ] && [ ! -L "$buildroot$f" ] ; then
            echo "%dir \"$ef\""
        else
            echo "\"$ef\""
        fi
    done ) >> "$specfile"
}

# File bin/epm-sh-install:


__fast_hack_for_filter_out_installed_rpm()
{
    LC_ALL=C xargs -n1 rpm -q 2>&1 | grep 'is not installed' |
        sed -e 's|^.*package \(.*\) is not installed.*|\1|g' |
        LC_ALL=C xargs -n1 rpm -q --whatprovides 2>&1 | grep 'no package provides' |
        sed -e 's|^.*no package provides \(.*\)|\1|g'
}

filter_out_installed_packages()
{
    [ -z "$skip_installed" ] && cat && return

    case $PMTYPE in
        yum-rpm|dnf-rpm|dnf5-rpm)
            if [ "$DISTRARCH" = "x86_64" ] && [ "$DISTRNAME" != "ROSA" ] ; then
                # shellcheck disable=SC2013
                for i in $(cat) ; do
                    is_installed "$(__print_with_arch_suffix $i .x86_64)" && continue
                    is_installed "$(__print_with_arch_suffix $i .noarch)" && continue
                    echo $i
                done
            else
                __fast_hack_for_filter_out_installed_rpm
            fi
            ;;
        *-rpm)
            __fast_hack_for_filter_out_installed_rpm
            ;;
        # dpkg -l lists some non ii status (un, etc)
        #"deb")
        #    LANG=C LC_ALL=C xargs -n1 dpkg -l 2>&1 | grep -i 'no packages found matching' |
        #        sed -e 's|\.\+$||g' -e 's|^.*[Nn]o packages found matching \(.*\)|\1|g'
        #    ;;
        *)
            local i
            # shellcheck disable=SC2013
            for i in $(cat) ; do
                is_installed $i || echo $i
            done
            ;;
    esac | sed -e "s|rpm-build-altlinux-compat[^ ]*||g" | filter_strip_spaces
}


filter_out_prefixed_installed_packages()
{
    [ -z "$skip_installed" ] && cat && return

    local i
    # shellcheck disable=SC2013
    for i in $(cat) ; do
        local di="$(echo "${i##*[:/]}")"
        is_installed $di || echo $i
    done | sed -e "s|rpm-build-altlinux-compat[^ ]*||g" | filter_strip_spaces
}


get_only_installed_packages()
{
    local installlist="$*"

    if echo "$installlist" | grep -q '[a-z][a-z0-9]*/' ; then
        # slow, but keep names
        estrlist exclude "$(echo "$installlist" | (skip_installed='yes' filter_out_prefixed_installed_packages))" "$installlist"
        return
    fi

    estrlist exclude "$(echo "$installlist" | (skip_installed='yes' filter_out_installed_packages))" "$installlist"
}


__epm_print_warning_for_nonalt_packages()
{
    [ -n "$dryrun" ] && return 0
    # only ALT
    [ "$BASEDISTRNAME" = "alt" ] || return 0

    # download only
    [ -n "$save_only$download_only" ] && return 0


    local i
    for i in $* ; do
        if epm_status_repacked "$i" ; then
            warning '%%% You are trying install package $i repacked from third-party software source. Use it at your own risk. %%%'
            continue
        fi

        if epm_status_thirdparty "$i" ; then
            [ "$allow_thirdparty_install" = "0" ] && fatal "Installing package $i from third-party source is forbidden by allow_thirdparty_install=0 in $CONFIGDIR/eepm.conf"
            warning '%%% You are trying install package $i from third-party software source. Use it at your own risk. %%%'
            continue
        fi

        if ! epm_status_original "$i" ; then
            [ "$allow_thirdparty_install" = "0" ] && fatal "Installing package $i not from official repository is forbidden by allow_thirdparty_install=0 in $CONFIGDIR/eepm.conf"
            warning '%%% You are trying install package $i not from official $DISTRNAME/$DISTRVERSION repository. Use it at your own risk. %%%'
            continue
        fi
    done
}

__epm_check_vendor()
{
    # don't check vendor if there are forced script options
    [ -n "$scripts$noscripts" ] && return
    [ -n "$dryrun" ] && return 0

    # only ALT
    [ "$BASEDISTRNAME" = "alt" ] || return 0


    local i
    for i in $* ; do
        bi="$(basename $i)"
        if ! epm_status_validate "$i" ; then
            # it is missed package probably (package remove case)
            if is_installed_real "$i" ; then
                warning 'Can'\''t get any info for $i package. Scripts are DISABLED for package $bi. Use --scripts if you need run scripts from such packages.'
                noscripts="--noscripts"
            fi
            # don't set --noscripts for virtual or non existent packages (will run scripts when remove by provides, see https://github.com/Etersoft/eepm/issues/236)
            continue
        fi

        local vendor
        vendor="$(epm print field Vendor for "$i")"

        if [ -z "$vendor" ] ; then
            warning 'Can'\''t get info about vendor for $i package. Scripts are DISABLED for package $bi. Use --scripts if you need run scripts from such packages.'
            noscripts="--noscripts"
            continue
        fi

        epm_status_original "$i" && continue
        epm_status_repacked "$i" && continue

        if __epm_vendor_ok_scripts "$vendor" ; then
            warning 'Scripts are ENABLED for package $bi from outside vendor $vendor (this vendor is listed in $CONFIGDIR/vendorallowscripts.list).  Use --noscripts if you need disable scripts in such packages.'
            continue
        fi

        if __epm_korinf_built "$i" "$vendor" ; then
            warning 'Scripts are ENABLED for package $bi built by Etersoft Korinf. Use --noscripts if you need disable scripts in such packages.'
            continue
        fi

        if __epm_package_ok_scripts "$i" ; then
            warning 'Scripts are ENABLED for package $bi from outside vendor $vendor (the package is listed in $CONFIGDIR/pkgallowscripts.list).  Use --noscripts if you need disable scripts in such packages.'
            continue
        fi
        warning 'Scripts are DISABLED for package $bi from outside vendor $vendor. Use --scripts if you need run scripts from such packages.'
        noscripts="--noscripts"
    done
}

__epm_repack_if_needed()
{
    local f
    for f in "$@" ; do
        [ "$(get_package_type "$f")" = "$PKGFORMAT" ] && continue
        docmd epm repack --install "$@"
        exit
    done
    return 1
}


# File bin/epm-sh-repo:


if [ -n "$EPM_APT_SOURCES_LIST" ] ; then
    APT_SOURCES_LIST="$EPM_APT_SOURCES_LIST"
    APT_SOURCES_LIST_D=''
    APT_ALL_SOURCES_LIST="$EPM_APT_SOURCES_LIST"
else
    APT_SOURCES_LIST="${EPM_APT_SOURCES_ROOT%/}/etc/apt/sources.list"
    APT_SOURCES_LIST_D="${EPM_APT_SOURCES_ROOT%/}/etc/apt/sources.list.d"
    APT_ALL_SOURCES_LIST="$APT_SOURCES_LIST_D/*.list $APT_SOURCES_LIST_D/*.sources $APT_SOURCES_LIST"
fi

__assure_root_for_apt_sources()
{
    [ -n "$EPM_APT_SOURCES_ROOT$EPM_APT_SOURCES_LIST" ] && return
    assure_root
}

__convert_deb822_to_oneline()
{
    local types="" uris="" suites="" components="" enabled=""
    while IFS= read -r line ; do
        case "$line" in
            Enabled:*) enabled="${line#Enabled: }" ;;
            Types:*) types="${line#Types: }" ;;
            URIs:*) uris="${line#URIs: }" ;;
            Suites:*) suites="${line#Suites: }" ;;
            Components:*) components="${line#Components: }" ;;
            ""|"#"*)
                if [ -n "$types" ] && [ -n "$uris" ] && [ -n "$suites" ] ; then
                    local prefix=""
                    [ "$enabled" = "no" ] && prefix="# "
                    local t u s
                    for t in $types ; do
                        for u in $uris ; do
                            for s in $suites ; do
                                echo "${prefix}${t} ${u} ${s} ${components}"
                            done
                        done
                    done
                fi
                types="" ; uris="" ; suites="" ; components="" ; enabled=""
                ;;
        esac
    done < "$1"
    # flush last block
    if [ -n "$types" ] && [ -n "$uris" ] && [ -n "$suites" ] ; then
        local prefix=""
        [ "$enabled" = "no" ] && prefix="# "
        local t u s
        for t in $types ; do
            for u in $uris ; do
                for s in $suites ; do
                    echo "${prefix}${t} ${u} ${s} ${components}"
                done
            done
        done
    fi
}

__find_deb822_files_by_pattern()
{
    local pattern="$1"
    local i
    for i in $APT_SOURCES_LIST_D/*.sources ; do
        test -r "$i" || continue
        __convert_deb822_to_oneline "$i" | grep -q -i -- "$pattern" && echo "$i"
    done
}

__deb822_disable()
{
    local file="$1"
    if grep -q "^Enabled:" "$file" ; then
        sudocmd sed -i -e 's/^Enabled:.*/Enabled: no/' "$file"
    else
        sudocmd sed -i -e '/^Types:/i Enabled: no' "$file"
    fi
}

__deb822_enable()
{
    local file="$1"
    sudocmd sed -i -e '/^Enabled:[[:space:]]*no/d' "$file"
}

__deb822_remove()
{
    sudocmd rm -v "$1"
}

__filter_repos_list()
{
    local i pattern
    [ -z "$*" ] && cat && return

    # Check if this is a full repo line (rpm or deb) - use literal matching for the entire string
    if echo "$1" | grep -q '^rpm\|^deb' && [ $# -eq 1 ] ; then
        grep -F -i -- "$1"
        return
    fi

    local result
    result="$(cat)"

    # process each argument preserving spaces in patterns
    for i in "$@" ; do
        case "$i" in
            ~*)
                # exclusion pattern
                pattern="${i#\~}"
                [ -z "$regexp" ] && pattern=$(__epm_glob_to_regexp "$pattern")
                result="$(echo "$result" | grep -E -i -v -- "$pattern")"
                ;;
            *)
                # inclusion pattern (AND logic)
                pattern="$i"
                [ -z "$regexp" ] && pattern=$(__epm_glob_to_regexp "$pattern")
                result="$(echo "$result" | grep -E -i -- "$pattern")"
                ;;
        esac
    done

    [ -n "$result" ] && echo "$result"
}

__epm_dnf_set_repo_enabled()
{
    local value="$1"
    shift
    local repo f ids found
    for repo in "$@" ; do
        found=''
        for f in /etc/yum.repos.d/*.repo ; do
            [ -e "$f" ] || continue
            if [ "$f" = "/etc/yum.repos.d/$repo.repo" ] || [ "$f" = "/etc/yum.repos.d/alt-$repo.repo" ] ; then
                ids="*"
            elif grep -q -F "[$repo]" "$f" ; then
                ids="$repo"
            else
                continue
            fi
            found=1
            local tmpfile
            tmpfile=$(mktemp) || fatal
            remove_on_exit $tmpfile
            awk -v ids="$ids" -v value="$value" '
                /^\[.*\]/ { insec = (ids == "*" || $0 == "[" ids "]"); print; if (insec) print "enabled=" value; next }
                insec && /^[[:space:]]*enabled[[:space:]]*=/ { next }
                { print }' "$f" >$tmpfile
            cmp -s $tmpfile "$f" && continue
            chmod 644 $tmpfile
            sudocmd cp $tmpfile "$f"
        done
        [ -n "$found" ] || warning 'Repo $repo is not found in /etc/yum.repos.d'
    done
    return 0
}

# File bin/epm-sh-search:


__epm_get_longest_word()
{
    local longest=""
    local word
    for word in "$@" ; do
        # skip exclusion patterns
        case "$word" in
            ~*) continue ;;
        esac
        # clean glob characters for PM search
        word=$(echo "$word" | sed -e "s/[?*\[\]]//g")
        [ -z "$word" ] && continue
        if [ ${#word} -gt ${#longest} ] ; then
            longest="$word"
        fi
    done
    echo "$longest"
}

__epm_glob_to_regexp()
{
    local pattern="$1"
    # escape: . { } +
    # keep \ ^ $ ( ) | [ ] for extended patterns and escaping
    echo "$pattern" | sed \
        -e 's|[.{}+]|\\&|g' \
        -e 's|\*|.*|g' \
        -e 's|?|.|g' \
        -e 's|\[!|\[^|g'
}

__epm_build_grep_filter()
{
    local i
    [ -z "$*" ] && return

    local list=""
    local listN=""

    # separate include and exclude patterns
    for i in "$@" ; do
        case "$i" in
            ~*)
                listN="$listN ${i#\~}"
                ;;
            *)
                list="$list $i"
                ;;
        esac
    done

    list=$(echo "$list" | sed 's/^ *//' | sed 's/ *$//')
    listN=$(echo "$listN" | sed 's/^ *//' | sed 's/ *$//' | sed 's/ /|/g')

    # convert to regexp (unless --regexp mode)
    if [ -z "$regexp" ] ; then
        list=$(__epm_glob_to_regexp "$list")
        listN=$(__epm_glob_to_regexp "$listN")
    fi

    # short mode: strip description
    if [ -n "$short" ] ; then
        echon " | sed -e 's| .*||g'"
    fi

    # exclusion filter
    [ -n "$listN" ] && echon " | grep -E -i -v -- \"$listN\""

    # inclusion filters (one per word if multiple)
    local word_count
    word_count=$(echo "$list" | wc -w)
    if [ "$word_count" -gt 1 ] ; then
        for i in $list ; do
            echon " | grep -E -i -- \"$i\""
        done
    fi

    # colorize matches
    local COLO=""
    for i in $list $listN ; do
        [ -n "$COLO" ] && COLO="$COLO|"
        COLO="$COLO$i"
    done

    if [ -n "$list" ] ; then
        echon " | grep -E -i $EGREPCOLOR -- \"($COLO)\""
    fi
}

__epm_colorize_pkg_names()
{
    if [ -z "$USETTY" ] ; then
        cat
        return
    fi

    # Use awk for reliable ANSI color handling
    awk -v cyan="$(printf '\033[36m')" -v reset="$(printf '\033[0m')" '
    {
        if (match($0, /^[^ ]+ - /)) {
            # format: "package - description"
            pkg = substr($0, 1, index($0, " - ") - 1)
            rest = substr($0, index($0, " - "))
            print cyan pkg reset rest
        } else if (match($0, /^[^ ]+$/)) {
            # format: "package" only
            print cyan $0 reset
        } else {
            print
        }
    }'
}

# File bin/epm-sh-warmup:

is_warmup_allowed()
{
    # disable warming up until set warmup in /etc/eepm/eepm.conf
    [ -n "$warmup" ] || return 1

    # disable warm if have no enough memory
    [ "$DISTRMEMORY" -ge 1024 ] && return 0
    warning "Skipping warmup bases due low memory size"
    return 1
}

__warmup_files()
{
    local D="$1"
    shift
    #showcmd "$*"
    [ -n "$D" ] && info "Warming up $D ..."
    # TODO: use progress, calc files size before
    docmd cat $* >/dev/null 2>/dev/null
}

warmup_rpmbase()
{
    is_warmup_allowed || return 0
    __warmup_files "rpm" "/var/lib/rpm/*"
}

warmup_dpkgbase()
{
    is_warmup_allowed || return 0
    __warmup_files "dpkg" "/var/lib/dpkg/*"
}

warmup_lowbase()
{
    case $PKGFORMAT in
        "rpm")
            warmup_rpmbase "$@"
            ;;
        "dpkg")
            warmup_dpkgbase "$@"
            ;;
        *)
            ;;
    esac
}

warmup_aptbase()
{
    is_warmup_allowed || return
    __warmup_files "apt" "/var/lib/apt/lists/* /var/cache/apt/*.bin"
}

warmup_hibase()
{
    case $PMTYPE in
        "apt-rpm"|"apt-dpkg")
            warmup_aptbase "$@"
            ;;
        *)
            ;;
    esac
}

warmup_bases()
{
    DISquiet=1 warmup_lowbase
    DISquiet=1 warmup_hibase
}

# File bin/epm-simulate:


__use_zypper_dry_run()
{
    a='' zypper install --help 2>&1 | grep -q -- "--dry-run" && echo "--dry-run"
}

__use_yum_assumeno()
{
    a='' yum --help 2>&1 | grep -q -- "--assumeno"
}


__check_yum_result()
{
    grep -q "^No package" $1 && return 1
    grep -q "^Complete!" $1 && return 0
    grep -q "Exiting on user [Cc]ommand" $1 && return 0
    # dnf issue
    grep -q "^Operation aborted." $1 && return 0
    # return default result by default
    return $2
}

__check_pacman_result()
{
    grep -q "^error: target not found:" $1 && return 1
    grep -q "^Total Installed Size:" $1 && return 0
    grep -q "^Total Download Size:" $1 && return 0
    # return default result by default
    return $2
}


_epm_do_simulate()
{
    local CMD
    local RES=0
    local filenames="$*"

    case $PMTYPE in
        apt-rpm|apt-dpkg)
            dryrun=--dry-run __epm_apt_install "$@"
            return $? ;;
        aptitude-dpkg)
            CMD="aptitude -s install"
            ;;
        yum-rpm)
            set_sudo
            if __use_yum_assumeno ; then
                store_output sudocmd yum --assumeno install $(echo "$filenames" | exp_with_rpm_version)
                __check_yum_result $RC_STDOUT $?
            else
                store_output sudocmd yum install $(echo "$filenames" | exp_with_rpm_version) <<EOF
n
EOF
                __check_yum_result $RC_STDOUT $?
            fi
            RES=$?
            clean_store_output
            return $RES ;;
        dnf-rpm|dnf5-rpm)
            set_sudo
            store_output sudocmd $DNFCMD --assumeno install $(echo "$filenames" | exp_with_rpm_version)
            __check_yum_result $RC_STDOUT $?
            RES=$?
            clean_store_output
            return $RES ;;
        urpm-rpm)
            CMD="urpmi --test --auto"
            ;;
        eopkg)
            CMD="eopkg --dry-run install"
            ;;
        pisi)
            CMD="pisi --dry-run install"
            ;;
        zypper-rpm)
            if ! __use_zypper_dry_run >/dev/null ; then
                fatal "zypper is too old: does not support --dry-run"
            fi
            CMD="zypper --non-interactive install --dry-run"
            ;;
        emerge)
            local res=0
            for pkg in $filenames ; do
            is_installed $pkg && continue
            docmd emerge --pretend $pkg && continue
            pkg=1
            break
            done
            return $res ;;
        opkg)
            docmd opkg --noaction install $filenames
            return $? ;;
        pacman)
            set_sudo
            store_output sudocmd pacman -v -S $filenames <<EOF
no
EOF
            __check_pacman_result $RC_STDOUT $?
            RES=$?
            clean_store_output
            return $RES ;;
        slackpkg)
            #docmd /usr/sbin/slackpkg -batch=on -default_answer=yes download
            # just try search every package
            # FIXME: epm_search have to return false status code if the package does not found
            local pkg res
            res=0
            for pkg in $filenames ; do
                # FIXME: -[0-0] does not work in search!
                # FIXME: we need strict search here (not find gst-plugins-base if search for gst-plugins
                # TODO: use short?
                # use verbose for get package status
                #pkg_filenames="$pkg-[0-9]" verbose=--verbose __epm_search_internal | grep -E "(installed|upgrade)" && continue
                #pkg_filenames="$pkg" verbose=--verbose __epm_search_internal | grep -E "(installed|upgrade)" && continue
                __epm_search_internal "$pkg" | grep -q "^$pkg-[0-9]" && continue
                res=1
                info "Package '$pkg' does not found in repository."
            done
            return $res ;;
        *)
            fatal 'Have no suitable simulate command for $PMTYPE'
            ;;
    esac

    sudocmd $CMD $filenames
}

epm_simulate()
{
    [ -z "$pkg_filenames" ] && info "Simulate: skipped due empty list" && return 22

    local filenames="$(echo $pkg_filenames | filter_out_installed_packages)"

    [ -z "$filenames" ] && info "Simulate: All packages are already installed" && return 0

    _epm_do_simulate $filenames
    local RES=$?
    if [ -z "$quiet" ] ; then
        if [ "$RES" = 0 ] ; then
            info 'Simulate result: $filenames package(s) CAN BE installed'
        else
            info "Simulate result: There are PROBLEMS with install some package(s)"
        fi
    fi
    return $RES
}

# File bin/epm-site:


PAOURL="https://packages.altlinux.org"

paoapi()
{
    # http://petstore.swagger.io/?url=http://packages.altlinux.org/api/docs
    assure_exists curl || return 1
    showcmd curl "$PAOURL/api/$1"
    a='' curl -s --header "Accept: application/json" "$PAOURL/api/$1"
}

get_pao_var()
{
    local FIELD="$1"
    #grep '"$FIELD"' | sed -e 's|.*"$FIELD":"||g' | sed -e 's|".*||g'
    internal_tools_json -b | grep -E "\[.*\"$FIELD\"\]" | sed -e 's|.*[[:space:]]"\(.*\)"|\1|g'
    return 0
}


run_command_if_exists()
{
    local CMD="$1"
    shift
    if is_command "$CMD" ; then
        docmd $CMD "$@"
        return 0
    fi
    return 1
}

open_browser()
{
    local i
    for i in xdg-open firefox chromium links ; do
        run_command_if_exists $i "$@" && return
    done
}

__query_package_hl_url()
{
    case $DISTRNAME in
        ALTLinux)
            paoapi srpms/$1 | get_pao_var url
            ;;
    esac
    return 1
}

query_package_url()
{
    local URL

    case $PMTYPE in
        *-rpm)
            # TODO: for binary packages?
            query_package_field URL "$1" || __query_package_hl_url "$1"
            #LANG=C epm info "$1"
            return
            ;;
        homebrew)
            docmd brew "$1" | grep "^From: " | sed -e "s|^From: ||"
            return
            ;;
    esac
    fatal "rpm based distro supported only. TODO: Realize via web service?"
}

get_locale()
{
    local loc
    loc=$(a='' natspec --locale 2>/dev/null)
    [ -n "$loc" ] || loc=$LANG
    echo $loc
}

get_pao_url()
{
    local loc
    loc=$(get_locale | cut -c1-2)
    case $loc in
        en|ru|uk|br)
            loc=$loc
            ;;
        *)
            loc=en
    esac
    echo "$PAOURL/$loc/Sisyphus/srpms"
}

query_altlinux_url()
{
    local URL
    local pkg="$1"
    case $PMTYPE in
        *-rpm)
            local srpm=$(print_srcname "$pkg")
            [ -n "$srpm" ] || fatal 'Can'\''t get source name for $pkg'
            echo "$(get_pao_url)/$srpm"
            return
            ;;
    esac
    fatal "rpm based distro supported only. TODO: Realize via web service?"
}

epm_site()
{

[ -n "$pkg_filenames" ] || fatal "Info: package name is missed"

local PAO=""
for f in $pkg_names $pkg_files ; do
    [ "$f" = "-p" ] && PAO="$f" && continue
    if [ -n "$PAO" ] ; then
        pkg_url=$(query_altlinux_url $f)
    else
        pkg_url=$(query_package_url $f)
    fi
    [ -n "$pkg_url" ] && open_browser "$pkg_url" && continue
    warning 'Can'\''t get URL for $f package'
done



}

# File bin/epm-stats:

epm_stats()
{
    case $PMTYPE in
        apk)
            CMD="apk stats"
            ;;
        *)
            fatal 'Have no suitable command for $PMTYPE in epm_stats()'
            ;;
        esac

    docmd $CMD "$@"
}

# File bin/epm-status:




__convert_pkgallowscripts_to_regexp()
{
    local tmpalf
    tmpalf="$(mktemp)" || fatal
    # copied from eget's filter_glob
    # check man glob
    # remove commentы and translate glob to regexp
    # TODO: Replaced only * and ?, not escaped . + | ( ) [ ] { } ^ $
    grep -v "^[[:space:]]*#" "$1" | grep -v "^[[:space:]]*$" | sed -e "s|\*|.*|g" -e "s|?|.|g" -e "s|^|^|" -e "s|$|\$|" >$tmpalf
    echo "$tmpalf"
}

__epm_package_name_ok_scripts()
{
    local name="$1"
    local alf="$CONFIGDIR/pkgallowscripts.list"
    [ -s "$alf" ] || return 1
    [ -n "$name" ] || return 1
    local tmpalf=$(__convert_pkgallowscripts_to_regexp "$alf")
    remove_on_exit $tmpalf
    echo "$name" | grep -q -f $tmpalf
    local res=$?
    rm $tmpalf
    return $res
}

__epm_package_ok_scripts()
{
    local pkg="$1"
    local name
    # TODO: improve epm print name and use it here
    name="$(epm print field Name for "$pkg" 2>/dev/null)"
    [ -n "$name" ] || return 1
    __epm_package_name_ok_scripts "$name"
}

__epm_vendor_ok_scripts()
{
    local vendor="$1"
    local alf="$CONFIGDIR/vendorallowscripts.list"
    [ -s "$alf" ] || return 1
    [ -n "$vendor" ] || return 1
    local tmpalf=$(__convert_pkgallowscripts_to_regexp "$alf")
    remove_on_exit $tmpalf
    echo "$vendor" | grep -q -f $tmpalf
    local res=$?
    rm $tmpalf
    return $res
}

__epm_korinf_built()
{
    local vendor="$2"
    [ -n "$vendor" ] || vendor="$(epm print field Vendor for "$1" 2>/dev/null)"
    [ "$vendor" = "Etersoft Korinf" ] && return 0

    # Korinf builds for ALT have ALT vendor, but are built by Etersoft builder
    local buildhost
    buildhost="$(epm print field BuildHost for "$1" 2>/dev/null)"
    case "$buildhost" in
        builder.hasher.altlinux.org|builder*.etersoft.ru)
            return 0
            ;;
    esac
    return 1
}

epm_status_installed()
{
    local pkg="$1"
    local needed="$2"
    local ver

    is_installed "$pkg" || return

    [ -z "$needed" ] && return

    ver=$(epm print version for package "$pkg" | head -n1)
    if [ -n "$ver" ] && [ "$(epm print compare version "$ver" "$needed")" = "-1" ] ; then
        return 1
    fi

    return 0
}


epm_status_installable()
{
    local pkg="$1"
    #LANG=C epm policy "$pkg" | grep Candidate >/dev/null 2>/dev/null
    if [ -n "$verbose" ] ; then
        docmd epm install --simulate "$pkg"
    else
        epm install --simulate "$pkg" >/dev/null
    fi
}

epm_status_certified()
{
    local pkg="$1"
    __epm_package_ok_scripts "$pkg" && return

    local vendor
    vendor="$(epm print field Vendor for "$pkg" 2>/dev/null)"
    [ -n "$vendor" ] || return
    __epm_vendor_ok_scripts "$vendor" && return
}


epm_status_supported() {
    local distro
    distro=$(epm print info -s)
    case "$distro" in
        alt|redos|rosa*|mos|astra|fedora|debian|ubuntu|almalinux|rhel)
            return 0
            ;;
        *)
            return 1
            ;;
    esac
}

epm_status_validate()
{
    local pkg="$1"
    local version="$(epm print field Version for "$pkg" 2>/dev/null)"
    [ -n "$version" ]
}

__epm_status_have_sign()
{
    local pkg="$1"
    local sig="$(epm print field sigpgp for "$pkg" 2>/dev/null)"
    [ "$sig" != "(none)" ] && return 0
    # check DSA signature (old packages signed with DSA key)
    sig="$(epm print field siggpg for "$pkg" 2>/dev/null)"
    [ "$sig" != "(none)" ]
}

epm_status_signed()
{
    local pkg="$1"
    case $DISTRNAME in
        ALTLinux)
            # use alt-rpmkeys-checksig for cryptographic signature verification
            assure_exists alt-rpmkeys-checksig alt-rpmkeys-utils || return 1
            if [ -n "$quiet" ] ; then
                alt-rpmkeys-checksig "$pkg" >/dev/null 2>&1
            else
                docmd alt-rpmkeys-checksig "$pkg"
            fi
            ;;
        *)
            # TODO: implement for other distros
            return 1
            ;;
    esac
}

__epm_status_rhel_vendor()
{
    local pkg="$1"
    local vendor="$(epm print field Vendor for "$pkg" 2>/dev/null)"
    local release="$(epm print release from package "$pkg" 2>/dev/null)"

    # 6.el10, 20.el10.alma.1, 12.el9_0
    echo "$release" | grep -q "\.el[0-9]" || return 1

    case "$vendor" in
        "AlmaLinux"|"Rocky Enterprise Software Foundation"|"CentOS"|"Red Hat, Inc."|"Oracle America"|"Fedora Project")
            return 0
            ;;
        "Koji")
            # some CentOS Stream packages
            [ "$DISTRNAME" = "CentOSStream" ] && return 0
            ;;
    esac
    return 1
}

epm_status_original()
{
    local pkg="$1"

    #is_installed $pkg || fatal "FIXME: implemented for installed packages as for now"
    local distribution="$(epm print field Distribution for "$pkg" 2>/dev/null )"
    local release="$(epm print release from package "$pkg" 2>/dev/null )"

    case $BASEDISTRNAME in
        almalinux|rhel)
            epm_status_validate $pkg || return 1
            epm_status_repacked $pkg && return 1
            __epm_status_rhel_vendor $pkg
            return
            ;;
    esac

    case $DISTRNAME in
        ALTLinux)
            epm_status_validate $pkg || return 1
            epm_status_repacked $pkg && return 1

            # not for all packages
            #[ "$(epm print field Vendor for package $pkg)" = "ALT Linux Team" ] || return

            echo "$distribution" | grep -q "^ALT" || return 1

            # mc in Sisyphus has not a signature
            #local sig
            #sig="$(epm print field sigpgp for "$pkg" 2>/dev/null )"
            #[ "$sig" = "(none)" ] && return 1

            # FIXME: how to check if the package is from ALT repo (verified)?
            echo "$release" | grep -q "^alt" || return 1

            local packager="$(epm print field Packager for "$pkg" 2>/dev/null )"
            # altlinux.ru, altlinux.org, altlinux.com, altlinux dot
            echo "$packager" | grep -q "altlinux" || return 1
            # otherwise any package from hasher is original
            local disttag="$(epm print field disttag for "$pkg" 2>/dev/null )"
            [ "$disttag" = "(none)" ] && return 1
            return 0
            ;;
        RedOS)
            epm_status_validate $pkg || return 1
            epm_status_repacked $pkg && return 1

            # RED OS 7: Distribution: RED SOFT, release *.el7
            # RED OS 8: Distribution: redos, Packager: RED SOFT, release *.red80
            local packager="$(epm print field Packager for "$pkg" 2>/dev/null )"
            echo "$distribution $packager" | grep -q "RED SOFT" || return 1
            echo "$release" | grep -q -E "el7|red[0-9]" || return 1
            return 0
            ;;
        ROSA*|MOSDesktop)
            epm_status_validate $pkg || return 1
            epm_status_repacked $pkg && return 1

            echo "$distribution" | grep -q "ROSA" || return 1
            return 0
            ;;
        Fedora)
            epm_status_validate $pkg || return 1
            epm_status_repacked $pkg && return 1

            echo "$distribution" | grep -q "Fedora Project" || return 1
            echo "$release" | grep -q "fc" || return 1
            return 0
            ;;
        Uncom)
            epm_status_validate $pkg || return 1
            epm_status_repacked $pkg && return 1

            echo "$release" | grep -qi "uncom" || return 1
            return 0
            ;;
        Ubuntu)
            epm_status_validate $pkg || return 1
            epm_status_repacked $pkg && return 1

            echo "$release" | grep -qi "ubuntu" || return 1
            return 0
            ;;
        Debian)
            epm_status_validate $pkg || return 1
            epm_status_repacked $pkg && return 1

            echo "$release" | grep -qi "debian" || return 1
            return 0
            ;;
        AstraLinux*)
            epm_status_validate $pkg || return 1
            epm_status_repacked $pkg && return 1

            local maintainer="$(epm print field Maintainer for "$pkg" 2>/dev/null)"
            echo "$release" | grep -qi "astra" && return 0
            echo "$maintainer" | grep -q "astralinux" && return 0
            echo "$maintainer" | grep -q "rusbitech" && return 0
            echo "$maintainer" | grep -q "Debian" && return 0
            echo "$maintainer" | grep -q "@debian.org" && return 0
            return 1
            ;;
        *)
            warning 'Status checking is not supported yet for $DISTRNAME'
            return 1
            ;;
    esac
    return 1
}

epm_status_repacked()
{
    local pkg="$1"

    # dpkg package missing packager field
    local repacked="$(epm print field Description for "$1" 2>/dev/null | grep -i "with EPM")"
    local packager="$(epm print field Packager for "$1" 2>/dev/null)"

    #is_installed $pkg || fatal "FIXME: implemented for installed packages as for now"

    case $PKGFORMAT in
        rpm)
            epm_status_validate $pkg || return
            [ "$packager" = "EPM <support@etersoft.ru>" ] && return 0
            [ "$packager" = "EPM <support@eepm.ru>" ] && return 0
            ;;
        deb)
            epm_status_validate $pkg || return

            # In packages repackaged via alien maintainer equal to $USER, it is better to use the package description
            [ ! -z "$repacked" ] && return 0
            # alien converted packages: Maintainer: root <support@eepm.ru>, Version: 3.5.16-epm1.repacked.1
            epm print field Maintainer for "$pkg" 2>/dev/null | grep -q "<support@eepm.ru>" && return 0
            epm print field Version for "$pkg" 2>/dev/null | grep -q -- "-epm[0-9]*\.repacked\." && return 0
            ;;
        *)
            fatal 'epm_status_repacked: unsupported $PKGNAME ($BASEDISTRNAME)'
            ;;
    esac
    return 1
}


epm_status_thirdparty()
{
    local pkg="$1"
    local distribution
    local repacked
    local maintainer

    #is_installed $pkg || fatal "FIXME: implemented for installed packages as for now"
    distribution="$(epm print field Distribution for "$pkg" 2>/dev/null )"
    #repacked="$(epm print field Description for "$1" 2>/dev/null | grep -qi "alien")"
    maintainer="$(epm print field Maintainer for "$pkg" 2>/dev/null)"

    case $BASEDISTRNAME in
        alt)
            epm_status_validate $pkg || return 1

            echo "$distribution" | grep -q "^EEPM" && return 1

            echo "$distribution" | grep -q "^ALT" || return 0

            local packager="$(epm print field Packager for "$pkg" 2>/dev/null )"
            # altlinux.ru, altlinux.org, altlinux.com, altlinux dot
            echo "$packager" | grep -q "altlinux" && return 1
            #echo "$packager" && grep -q "basealt" && return 1
            return 0
            ;;
        redos)
            epm_status_validate $pkg || return 1

            epm_status_original $pkg && return 1
            echo "$distribution" | grep -q "^EEPM" && return 1
            epm_status_repacked $pkg && return 1
            return 0
            ;;
        rosa*|mos)
            epm_status_validate $pkg || return 1

            echo "$distribution" | grep -q "^ROSA" && return 1
            echo "$distribution" | grep -q "^EEPM" && return 1
            return 0
            ;;
        fedora)
            epm_status_validate $pkg || return 1

            echo "$distribution" | grep -q "^Fedora Project" && return 1
            echo "$distribution" | grep -q "^EEPM" && return 1
            return 0
            ;;
        almalinux|rhel)
            epm_status_validate $pkg || return 1

            __epm_status_rhel_vendor $pkg && return 1
            epm_status_repacked $pkg && return 1
            return 0
            ;;
        debian|ubuntu)
            epm_status_validate $pkg || return 1

            # On UncomOS maintainer Ubuntu and Debian * team
            echo "$maintainer" | grep -q "Debian" && return 1
            echo "$maintainer" | grep -q "Ubuntu" && return 1
            epm_status_repacked $pkg && return 1
            return 0
            ;;
        astra)
            epm_status_validate $pkg || return 1

            local release="$(epm print release from package "$pkg" 2>/dev/null)"
            echo "$release" | grep -qi "astra" && return 1
            echo "$maintainer" | grep -q "Debian" && return 1
            echo "$maintainer" | grep -q "@debian.org" && return 1
            echo "$maintainer" | grep -q "astralinux" && return 1
            echo "$maintainer" | grep -q "rusbitech" && return 1
            epm_status_repacked $pkg && return 1
            return 0
            ;;
        *)
            fatal "Unsupported $BASEDISTRNAME"
            ;;
    esac
    return 1
}


epm_status_help()
{
    message 'epm status - check status of the package and return result via exit code
Usage: epm status [options] <package> [version]'
    echo ''
    echog 'Options:'
    get_help HELPOPT $SHAREDIR/epm-status
}

epm_status()
{
    local option="$1"

    if [ -z "$1" ] ; then
        epm_status_help >&2
        exit 1
    fi

    shift

    # TODO: allow both option
    case "$option" in
        -h|--help)            # HELPOPT: show this help
            epm_status_help
            return
            ;;
        --installed)          # HELPOPT: check if package is installed (not older than version if specified)
            epm_status_installed "$@"
            return
            ;;
        --installable)        # HELPOPT: check if package can be installed from the repo
            epm_status_installable "$@"
            return
            ;;
        --original)           # HELPOPT: check if package is from distro repo
            epm_status_original "$@"
            return
            ;;
        --certified)          # HELPOPT: check if package is certified for install without repacking
            epm_status_certified "$@"
            return
            ;;
        --thirdparty)         # HELPOPT: check if package is from a third-party source
            epm_status_thirdparty "$@"
            return
            ;;
        --repacked)           # HELPOPT: check if package was repacked with epm repack
            epm_status_repacked "$@"
            return
            ;;
        --valid)              # HELPOPT: check if package is accessible (we can get fields from it)
            epm_status_validate "$@"
            return
            ;;
        --supported)          # HELPOPT: check if distribution is supported by epm status
            epm_status_supported
            return
            ;;
        --allowed-scripts|--third-party|--thirdpart)
            # aliases handled by corresponding options above
            case "$option" in
                --allowed-scripts) epm_status_certified "$@" ;;
                *) epm_status_thirdparty "$@" ;;
            esac
            return
            ;;
        -*)
            fatal 'Unknown option $option, use epm status --help to get info'
            ;;
        *)
            fatal 'No option before $option, use epm status --help to get info'
            ;;
    esac

    epm_status_help >&2
    fatal "Run with appropriate option"
}

# File bin/epm-tool:

epm_tool_help()
{
    message "Tools embedded in epm:"
    get_help HELPCMD $SHAREDIR/epm-tool

    message '
  Examples:
    epm tool eget -U http://ya.ru
    epm tool estrlist union a b a c
    epm tool erc archive.zip
'
}

epm_tool()
{
    local WHAT="$1"
    shift

    case "$WHAT" in
        "")
            fatal "Use epm tool --help to get help."
            ;;
        "-h"|"--help"|"help")
            epm_tool_help
            ;;
        "eget")                      # HELPCMD: downloading tool (simular to wget or curl)
            showcmd eget "$@"
            eget "$@"
            ;;
        "erc")                       # HELPCMD: universal archive manager
            showcmd erc "$@"
            erc "$@"
            ;;
        "ercat")                     # HELPCMD: universal file uncompressor
            showcmd ercat "$@"
            ercat "$@"
            ;;
        "estrlist")                  # HELPCMD: string operations
            showcmd estrlist "$@"
            estrlist "$@"
            ;;
        "json")                      # HELPCMD: json operations
            if [ "$1" = "--help" ] || [ "$1" = "-h" ] ; then
                echo "epm tool json - JSON parsing tool"
                echo
                echo "Usage:"
                echo "  epm tool json [options]              - parse JSON from stdin"
                echo "  epm tool json --get-json-value URL field  - get field value from JSON URL"
                echo
                echo "Options:"
                echo "  -b       Brief output (leaf only + prune empty)"
                echo "  -l       Leaf only"
                echo "  -p       Prune empty"
                echo
                echo "Examples:"
                echo "  echo '{\"version\":\"1.0\"}' | epm tool json -b"
                echo "  epm tool json --get-json-value https://api.example.com/info.json version"
                return
            fi
            # epm tool json --get-json-value URL field
            if [ "$1" = "--get-json-value" ] ; then
                local url="$2"
                local field="$3"
                [ -n "$url" ] || fatal "Use: epm tool json --get-json-value URL field"
                [ -n "$field" ] || fatal "Use: epm tool json --get-json-value URL field"
                get_json_value "$url" "$field"
                return
            fi
            showcmd json "$@"
            $CMDSHELL internal_tools_json "$@"
            ;;
        "yaml")                      # HELPCMD: parse yaml operations
            showcmd yaml "$@"
            $CMDSHELL $SHAREDIR/tools_yaml "$@"
            ;;
        "which")                    # HELPCMD: which like command (no output to stderr, can works without which package)
            print_command_path "$@"
            ;;
        *)
            fatal 'Unknown command $ epm tool $WHAT. Use epm print help for get help.'
            ;;
    esac
}

# File bin/epm-update:



__analyze_apt_update_errors()
{
    local LOG="$1"
    [ -s "$LOG" ] || return

    local has_error=""

    # Check for stale girar tasks
    local stale_tasks="$(grep -oE 'http://git\.altlinux\.org/tasks/[0-9]+' "$LOG" | sort -u)"
    if [ -n "$stale_tasks" ] ; then
        has_error=1
        warning 'Stale girar task repositories detected:'
        echo "$stale_tasks" | while read task_url ; do
            local task_id="$(echo "$task_url" | grep -oE '[0-9]+$')"
            echo "  $task_url"
        done
        info 'To remove stale tasks, run:'
        echo "$stale_tasks" | while read task_url ; do
            local task_id="$(echo "$task_url" | grep -oE '[0-9]+$')"
            echo "  epm repo remove $task_id"
        done
    fi

    # Check for DNS resolution errors
    if grep -qE 'Could not resolve|Temporary failure resolving' "$LOG" ; then
        has_error=1
        warning 'DNS resolution problems detected. Check your network connection and DNS settings.'
    fi

    # Check for certificate errors
    if grep -qE 'Certificate verification failed|SSL certificate problem' "$LOG" ; then
        has_error=1
        warning 'SSL certificate verification failed. Check system time or update ca-certificates.'
    fi

    # Check for connection timeouts
    if grep -qE 'Connection timed out|Unable to connect' "$LOG" ; then
        has_error=1
        warning 'Connection timeout. Check your network connection or try again later.'
    fi

    # Check for 404 errors (deleted repos)
    if grep -qE '404[[:space:]]+Not Found' "$LOG" ; then
        has_error=1
        warning 'Some repositories return 404 Not Found. They may have been removed.'
        info 'Check your repository list with: epm repo list'
    fi

    [ -n "$has_error" ] || return 0
}

get_latest_version()
{
    URL="https://eepm.ru/app-versions"
    #update_url_if_need_mirrored
    local var
    # do not hang forever on a stalled connection
    var="$(docmd eget -q --timeout 20 --read-timeout 60 -O- "$URL/$1")" || return
    echo "$var" | head -n1 | cut -d" " -f1
}

__get_korinf_epm_version()
{
    local url
    url="$(__epm_korinf_site_mask eepm)" || return
    basename "$url" | sed -n -e 's|^eepm[-_]\([0-9][0-9.]*\)[-_].*|\1|p'
}

__check_for_epm_version()
{
    info 'Checking for latest EPM version in Korinf repository...'
    local latest="$(__get_korinf_epm_version)"
    # fallback: app-versions is updated by the bot with a delay up to a day
    [ -n "$latest" ] || latest="$(get_latest_version eepm)"
    if [ -z "$latest" ] ; then
        warning "Can't retrieve latest EPM version info."
        return 1
    fi
    local res="$(epm print compare "$EPMVERSION" "$latest")"
    if [ "$res" != "-1" ] ; then
        info 'EPM $EPMVERSION is up to date.'
        return 1
    fi
    [ "$1" = "--notify" ] && info 'Latest EPM version is $latest. You have version $EPMVERSION running.' && info "You can update eepm with \$ epm ei command."
    return 0
}

__notify_about_epm_version()
{
    # skip update checking for eepm from repo (ALT bug #44314)
    epm status --original eepm && return 1

    __check_for_epm_version --notify
}

__save_available_packages()
{
    [ -d "$epm_vardir" ] || return 0

    # TODO: ignore in docker
    # update list only if the system supports bash completion
    [ -d /etc/bash_completion.d ] || return 0

    # HACK: too much time (5 minutes) on deb systems in a docker
    # [ $PMTYPE = "apt-dpkg" ] && return 0

    info "Retrieving list of all available packages (for autocompletion) ..."
    # can ask sudo later
    set_sudo
    short=--short update=update epm_list_available | sort | sudorun tee $epm_vardir/available-packages >/dev/null
}

__epm_update_content_index()
{
case $PMTYPE in
    apt-rpm)
        update_alt_contents_index
        return
        ;;
    apt-dpkg)
        is_command apt-file || return 0
        try_assure_exists apt-file || return 0
        sudocmd apt-file update
        ;;
esac

}

__epm_list_content_index()
{
case $PMTYPE in
    apt-rpm)
        cat $ALT_CONTENTS_INDEX_LIST
        return
        ;;
esac

}

__epm_update_apt()
{
    # hack against cd to cwd in apt-get on ALT
    case $PMTYPE in
        apt-rpm) cd / ;;
    esac

    local APTOPTIONS="$dryrun $(subst_option non_interactive -y) $(subst_option debug "-o Acquire::Verbose=1 -o Debug::pkgAcquire::Auth=1 -o Debug::identcdrom=1 -o Debug::Acquire::http=1 ")"
    local UPDATE_LOG
    UPDATE_LOG="$(mktemp)" || fatal
    remove_on_exit "$UPDATE_LOG"
    local CMDSTATUS="$UPDATE_LOG.status"
    showcmd apt-get $__EPM_APT_REPO_OPTIONS update $APTOPTIONS
    ( sudorun apt-get $__EPM_APT_REPO_OPTIONS update $APTOPTIONS 2>&1 ; echo $? >"$CMDSTATUS" ) | tee "$UPDATE_LOG"
    ret="$(cat "$CMDSTATUS")"
    rm -f "$CMDSTATUS"

    case $PMTYPE in
        apt-rpm) cd - >/dev/null ;;
    esac

    if [ "$ret" != "0" ] && [ -z "$quiet" ] ; then
        __analyze_apt_update_errors "$UPDATE_LOG"
    fi
    return $ret
}

__epm_update()
{

    info "Running update the package index files from remote package repository database ..."

local ret=0
warmup_hibase

case $PMTYPE in
    apm-rpm)
        sudocmd apm system update
        return
        ;;
esac

case $PMTYPE in
    apt-rpm|apt-dpkg)
        __epm_update_apt
        return
        ;;
    apm-rpm)
        sudocmd apm system update
        ;;
    packagekit)
        docmd pkcon refresh
        ;;
    #snappy)
    #    sudocmd snappy
    #    ;;
    aptitude-dpkg)
        sudocmd aptitude update || return
        ;;
    yum-rpm)
        sudocmd yum makecache
        ;;
    dnf-rpm|dnf5-rpm)
        sudocmd $DNFCMD makecache --refresh
        ;;
    urpm-rpm)
        sudocmd urpmi.update -a
        ;;
    pacman)
        sudocmd pacman -S -y
        sudocmd pacman -F -y
        ;;
    aura)
        sudocmd aura -A -y
        ;;
    zypper-rpm)
        sudocmd zypper $(subst_option non_interactive --non-interactive) refresh
        ;;
    emerge)
        sudocmd emerge --sync
        ;;
    slackpkg)
        sudocmd /usr/sbin/slackpkg -batch=on update
        ;;
    deepsolver-rpm)
        sudocmd ds-update
        ;;
    npackd)
        sudocmd packdcl detect # get packages from MSI database
        ;;
    homebrew)
        docmd brew update
        ;;
    opkg)
        sudocmd opkg update
        ;;
    eopkg)
        sudocmd eopkg update-repo
        ;;
    stplr)
        sudocmd stplr refresh
        ;;
    pisi)
        sudocmd pisi update-repo
        ;;
    apk)
        sudocmd apk update
        ;;
    nix)
        sudocmd nix-channel --update
        ;;
    pkgsrc)
        # portsnap extract for the first time?
        sudocmd portsnap fetch update
        ;;
    aptcyg)
        sudocmd apt-cyg update
        ;;
    xbps)
        sudocmd xbps-install -S
        ;;
    winget)
        sudocmd winget source update
        ;;
    *)
        fatal 'Have no suitable update command for $PMTYPE'
        ;;
esac
}


epm_update()
{
    if [ "$1" = "--help" ] ; then
        message "Usage: epm update [options]
    Options:
        --content-index       Update content index only
        --check-apt-db-days   Check APT DB update status
"
        return
    fi

    if [ "$1" = "--list-content-index" ] ; then
        __epm_list_content_index
        return
    fi
    if [ "$1" = "--content-index" ] ; then
        __epm_update_content_index
        return
    fi
    if [ "$1" = "--check-apt-db-days" ] ; then
        __epm_check_apt_db_days && info "APT DB is up to date"
        return
    fi

    # update with args is the alias for upgrade
    #if [ -n "$*" ] ; then
    #    epm upgrade "$@"
    #    return
    #fi

    [ -n "$quiet" ] || __notify_about_epm_version

    __epm_update "$@" || return

    __epm_touch_pkg

    __save_available_packages

    __epm_update_content_index

    return 0
}

# File bin/epm-upgrade:



__check_upgrade_conditions()
{
    #[ "$BASEDISTRNAME" = "alt" ] || return 0
    [ "$DISTRVERSION" = "Sisyphus" ] || return 0

    # fast skip if already updated
    [ -L "/bin" ] && return 0

    # https://www.altlinux.org/Usrmerge
    epm status --installed filesystem 3.1 && return 0
    info "Installing usrmerge-hier-convert to merge file hierarhy, check https://www.altlinux.org/Usrmerge."
    epm upgrade vim-minimal vim-console
    epm install usrmerge-hier-convert
    return 0
}

epm_upgrade_alt_tasks()
{

    prepare_task_packages "$@"

    [ -n "$verbose" ] && info "Packages from task(s): $installlist"

    [ -n "$full" ] || installlist="$(__epm_alt_task_drop_devel "$installlist")"

    # plain package names (without a task) are upgraded from the repos too
    installlist="$(estrlist union "$installlist $plain_packages")"

    # install only installed packages (simulate upgrade packages)
    installlist="$(get_only_installed_packages "$installlist")"

    [ -n "$verbose" ] && info "Packages to upgrade: $installlist"

    if [ -z "$installlist" ] ; then
        warning 'There is no installed packages for upgrade from task' "$*"
        return 22
    fi

    __epm_install_alt_task_list "$installlist" $unique_tasks
}

epm_upgrade()
{
    if [ -n "$exclude" ] ; then
        __epm_exclude_apply || return 1
    fi

    __epm_upgrade_do "$@"
    local _ret=$?

    if [ -n "$exclude" ] ; then
        __epm_exclude_restore
    fi

    return $_ret
}

__epm_upgrade_download_only()
{
    # named packages/files/urls: download to the current dir (as install --download-only does)
    if [ -n "$pkg_names$pkg_files$pkg_urls" ] ; then
        (pkg_names="$pkg_names" pkg_files="$pkg_files" pkg_urls="$pkg_urls" epm_install)
        return $?
    fi

    # bare: download all upgradable packages via the native backend flag (into the package cache)
    info "Downloading packages for upgrade ..."
    case $PMTYPE in
        apt-rpm|apt-dpkg)
            sudocmd apt-get $__EPM_APT_REPO_OPTIONS $(subst_option non_interactive -y) -d dist-upgrade
            ;;
        dnf-rpm|dnf5-rpm)
            sudocmd $DNFCMD $(subst_option non_interactive -y) upgrade --downloadonly
            ;;
        yum-rpm)
            sudocmd yum $(subst_option non_interactive -y) upgrade --downloadonly
            ;;
        pacman)
            sudocmd pacman -Suw $(subst_option non_interactive --noconfirm) $force
            ;;
        *)
            warning 'Download only for "upgrade all" is not implemented for $PMTYPE, specify package names'
            return 1
            ;;
    esac
}

__epm_upgrade_do()
{
    local CMD

    # it is useful for first time running
    update_repo_if_needed

    warmup_bases

    if [ "$BASEDISTRNAME" = "alt" ] ; then
        if is_taskarg "$@" ; then
            epm_upgrade_alt_tasks "$@"
            return
        fi

        if [ -z "$*" ] && [ -z "$download_only" ] ; then
            __epm_check_container_issue_43533

            __check_upgrade_conditions || fatal "upgrade conditions is not satisfied."
        fi

    fi

    # Solus supports upgrade for a package (with all dependencies)
    if [ -n "$1" ] && [ "$DISTRNAME" = "Solus" ] ; then
        sudocmd eopkg upgrade "$@"
        return
    fi

    # if possible, it will put pkg_urls into pkg_files and reconstruct pkg_filenames
    if [ -n "$pkg_urls" ] ; then
        info "Downloading packages assigned to upgrade ..."
        __handle_pkg_urls_to_install
    fi

    if [ -n "$download_only" ] ; then
        __epm_upgrade_download_only "$@"
        return
    fi

    info "Running command for upgrade packages"


    case $PMTYPE in
        *-rpm)
            # upgrade only install files from the list
            if [ -n "$pkg_files" ] ; then
                #sudocmd rpm -Fvh $pkg_files
                (pkg_files=$pkg_files force="$force -F" epm_install)
                return
            elif [ -n "$pkg_names" ] ; then
                # hack for https://bugzilla.altlinux.org/41225
                case "$pkg_names" in
                    -*)
                        fatal 'Option $pkg_names is not allowed here'
                esac
                (pkg_names=$(get_only_installed_packages $pkg_names) epm_install)
                return
            fi
        ;;
    esac

    case $PMTYPE in
    apt-rpm|apt-dpkg)
        local APTOPTIONS="$dryrun $(subst_option non_interactive -y) $(subst_option debug "-V -o Debug::pkgMarkInstall=1 -o Debug::pkgProblemResolver=1")"
        if [ -n "$parallel" ] && [ "$PMTYPE" = "apt-rpm" ] ; then
            info "Downloading packages to the cache... "
            __epm_alt_download_to_cache $APTOPTIONS dist-upgrade
        fi

        # --force-yes is deprecated in Debian apt, use --allow-* instead
        local apt_force_yes="$force_yes"
        [ "$PMTYPE" = "apt-dpkg" ] && [ "$apt_force_yes" = "--force-yes" ] && apt_force_yes="--allow-unauthenticated --allow-downgrades --allow-change-held-packages"
        CMD="apt-get $__EPM_APT_REPO_OPTIONS $APTOPTIONS $noremove $apt_force_yes dist-upgrade"
        ;;
    apm-rpm)
        CMD="apm system upgrade"
        ;;
    aptitude-dpkg)
        CMD="aptitude dist-upgrade"
        ;;
    packagekit)
        docmd pkcon update
        return
        ;;
    yum-rpm)
        local OPTIONS="$(subst_option non_interactive -y)"
        # can do update repobase automagically
        CMD="yum $OPTIONS upgrade $*"
        ;;
    dnf-rpm|dnf5-rpm)
        local OPTIONS="$(subst_option non_interactive -y) $__EPM_DNF_REPO_OPTIONS"
        # keep kernel modules for all installed kernels
        if [ "$BASEDISTRNAME" = "alt" ] ; then
            OPTIONS="$OPTIONS $(__alt_dnf_installonly_opt)"
        fi
        sudocmd_dnf $OPTIONS upgrade "$@"
        return
        ;;
    snappy)
        CMD="snappy update"
        ;;
    urpm-rpm)
        # or --auto-select --replace-files
        CMD="urpmi --update --auto-select $*"
        ;;
    zypper-rpm)
        CMD="zypper $(subst_option non_interactive --non-interactive) dist-upgrade"
        ;;
    pacman)
        CMD="pacman -S -u $force $(subst_option non_interactive --noconfirm)"
        ;;
    aura)
        CMD="aura -A -u"
        ;;
    emerge)
        CMD="emerge -NuDa world"
        ;;
    conary)
        CMD="conary updateall"
        ;;
    pkgsrc)
        CMD="freebsd-update fetch install"
        ;;
    pkgng)
        CMD="pkg upgrade"
        ;;
    redox-pkg)
        CMD="pkg upgrade"
        ;;
    apk)
        CMD="apk upgrade"
        ;;
    choco)
        CMD="choco update all"
        ;;
    homebrew)
        #CMD="brew upgrade"
        sudocmd brew upgrade $(a='' brew outdated)
        return
        ;;
    opkg)
        CMD="opkg upgrade"
        ;;
    eopkg)
        CMD="eopkg upgrade"
        ;;
    stplr)
        CMD="stplr upgrade"
        ;;
    pisi)
        CMD="pisi upgrade"
        ;;
    slackpkg)
        CMD="/usr/sbin/slackpkg upgrade-all"
        ;;
    guix)
        CMD="guix package -u"
        ;;
    appget)
        CMD="$PMTYPE update-all"
        ;;
    winget)
        if [ -z "$1" ] ; then
            sudocmd winget upgrade --all
            return
        fi
        CMD="winget upgrade"
        ;;
    aptcyg)
        # shellcheck disable=SC2046
        docmd_foreach "epm install" $(short=1 epm packages)
        return
        ;;
    xbps)
        CMD="xbps-install -Su"
        ;;
    nix)
        CMD="nix-env -u $dryrun"
        ;;
    termux-pkg)
        CMD="pkg upgrade"
        ;;
    *)
        fatal 'Have no suitable command for $PMTYPE in epm_upgrade()'
        ;;
    esac

    sudocmd $CMD "$@"

}

# File bin/epm-Upgrade:


epm_Upgrade()
{
    epm_update
    epm_upgrade "$@"
}

# File bin/epm-whatdepends:



epm_whatdepends()
{
    local CMD
    local pkg

case "$BASEDISTRNAME:$PMTYPE" in
    "alt:apt-rpm"|"alt:apm-rpm")
        [ -n "$@" ] || fatal "Missed package name or some provides"
        pkg="$(print_name "$@")"
        set_aptcache

        if [ -z "$verbose" ] ; then
            showcmd $APTCACHE whatdepends $pkg
            if [ -n "$short" ] ; then
                a= $APTCACHE whatdepends $pkg | grep "^  [^ ]" | sed -e "s|[0-9]*:||" | grep -E -v "(i586-|-debuginfo)" | sed -e 's|[@:].*||' -e "s|-[0-9].*||g" -e 's|^ *||' -e 's/\.32bit//g'
            else
                a= $APTCACHE whatdepends $pkg | grep "^  [^ ]" | sed -e "s|[0-9]*:||" | grep -E -v "(i586-|-debuginfo)"
            fi
            return
        fi
        CMD="$APTCACHE whatdepends"
        docmd $CMD $pkg
        return
        ;;
esac

[ -n "$pkg_files" ] && fatal "whatdepends does not handle files"
[ -n "$pkg_names" ] || fatal "whatdepends: package name is missed"
pkg="$(print_name $pkg_names)"

case $PMTYPE in
    apt-rpm)
        set_aptcache
        CMD="$APTCACHE whatdepends"
        ;;
    apt-dpkg|aptitude-dpkg)
        set_aptcache
        CMD="$APTCACHE rdepends"
        ;;
    aptitude-dpkg)
        CMD="aptitude why"
        ;;
    packagekit)
        CMD="pkcon depends-on"
        ;;
    yum-rpm)
        CMD="repoquery --whatrequires"
        ;;
    urpm-rpm)
        CMD="urpmq --whatrequires"
        ;;
    dnf-rpm|dnf5-rpm)
        # check command: dnf repoquery --whatrequires
        # --whatrequires takes the next arg as its value, so it must be the last option
        CMD="$DNFCMD repoquery $([ -n "$short" ] && echo '--qf %{name}\n') --whatrequires"
        ;;
    emerge)
        assure_exists equery
        CMD="equery depends -a"
        ;;
    homebrew)
        CMD="brew uses"
        ;;
    pkgng)
        CMD="pkg info -r"
        ;;
    aptcyg)
        CMD="apt-cyg rdepends"
        ;;
    opkg)
        CMD="opkg whatdepends"
        ;;
    eopkg)
        showcmd eopkg info $pkg
        # eopkg info prints it only from repo info
        LC_ALL=C a='' eopkg info $pkg | grep "^Reverse Dependencies" | sed -e "s|Reverse Dependencies[[:space:]]*: ||" | grep -v "^$"
        return
        ;;
    pisi)
        showcmd pisi info $pkg
        # pisi info prints it only from repo info
        LC_ALL=C a='' pisi info $pkg | grep "^Reverse Dependencies" | sed -e "s|Reverse Dependencies[[:space:]]*: ||" | grep -v "^$"
        return
        ;;
    xbps)
        CMD="xbps-query -X"
        ;;
    *)
        fatal 'Have no suitable command for $PMTYPE in epm_whatdepends()'
        ;;
esac

docmd $CMD $pkg

}

# File bin/epm-whatprovides:


epm_whatprovides_help()
{
    message 'epm whatprovides - print packages that provide the given target
Usage: epm whatprovides [options] <target>
'
    get_help HELPOPT $SHAREDIR/epm-whatprovides
}

__epm_whatprovides_installed()
{
    local pkg="$*"

    case $PMTYPE in
        *-rpm)
            if [ -n "$short" ] ; then
                docmd rpm -q --whatprovides --queryformat '%{name}\n' $pkg
            else
                docmd rpm -q --whatprovides $pkg
            fi
            ;;
        *-dpkg)
            # get providers list from apt-cache and filter to installed
            local providers
            set_aptcache
            providers="$($APTCACHE showpkg $pkg 2>/dev/null | sed -n '/^Reverse Provides:/,$ {/^Reverse Provides:/d; p}' | awk '{print $1}' | sort -u)"
            [ -n "$providers" ] || return 1
            local p
            for p in $providers ; do
                dpkg -l "$p" 2>/dev/null | grep -q '^ii' || continue
                if [ -n "$short" ] ; then
                    echo "$p"
                else
                    dpkg-query -W "--showformat=\${Package}-\${Version}\n" "$p" 2>/dev/null
                fi
            done
            ;;
        pacman)
            if [ -n "$short" ] ; then
                docmd pacman -Q $pkg | sed -e 's| .*||'
            else
                docmd pacman -Q $pkg
            fi
            ;;
        *)
            fatal 'Have no suitable command for $PMTYPE in __epm_whatprovides_installed()'
            ;;
    esac
}

epm_whatprovides()
{
    local CMD
    [ -n "$pkg_url" ] && fatal "whatprovides does not handle URLs"

    case "$pkg_options" in
        -h|--help)            # HELPOPT: show this help
            epm_whatprovides_help
            return
            ;;
        --installed)          # HELPOPT: search only installed packages
            shift
            ;;
    esac

    [ -n "$pkg_files$pkg_names" ] || fatal "whatprovides: package name is missed"
    local pkg=$(print_name $pkg_files $pkg_names)

    if [ "$pkg_options" = "--installed" ] ; then
        __epm_whatprovides_installed $pkg
        return
    fi

case $PMTYPE in
    conary)
        CMD="conary repquery --what-provides"
        ;;
    apt-rpm|apt-dpkg|aptitude-dpkg)
        LC_ALL=C docmd apt-get install --print-uris $pkg | grep "^Selecting" | cut -f2 -d" "
        return
        ;;
    yum-rpm)
        CMD="yum whatprovides"
        ;;
    urpm-rpm)
        CMD="urpmq --whatprovides"
        ;;
    dnf-rpm|dnf5-rpm)
        CMD="$DNFCMD repoquery --whatprovides"
        ;;
    zypper-rpm)
        CMD="zypper what-provides"
        ;;
    opkg)
        CMD="opkg whatprovides"
        ;;
    *)
        fatal 'Have no suitable command for $PMTYPE in epm_whatprovides()'
        ;;
esac

docmd $CMD $pkg

}

################# incorporate bin/distr_info #################
internal_distr_info()
{
# 2007-2026 (c) Vitaly Lipatov <lav@etersoft.ru>
# 2007-2026 (c) Etersoft
# 2007-2026 Public domain

# You can set ROOTDIR to root system dir
#ROOTDIR=

PROGVERSION="20260206"

# TODO: check /etc/system-release

# Check for DISTRO specific file in /etc
distro()
{
    #[ -n "$ROOTDIR" ] || return
    # fill global DISTROFILE
    DISTROFILE="$ROOTDIR/etc/$1"
    [ -f "$DISTROFILE" ]
}

# Has a distro file the specified word?
has()
{
    [ -n "$DISTROFILE" ] || exit 1
    grep "$*" "$DISTROFILE" >/dev/null 2>&1
}

# detect bash
is_bash()
{
    [ -n "$BASH_VERSION" ]
}

# print a path to the command if exists in $PATH
if is_bash ; then
print_command_path()
{
    type -fpP -- "$1" 2>/dev/null
}
else
print_command_path()
{
    command -v "$1" 2>/dev/null
}
fi

# check if <arg> is a real command
is_command()
{
    print_command_path "$1" >/dev/null
}
##########################3


firstupper()
{
    # FIXME: works with GNU sed only
    echo "$*" | sed 's/.*/\u&/'
}

tolower()
{
    # tr is broken in busybox (checked with OpenWrt)
    #echo "$*" | tr "[:upper:]" "[:lower:]"
    echo "$*" | awk '{print tolower($0)}'
}

# copied from estrlist
firstword()
{
        echo "$*" | cut -f1 -d" "
}

lastword()
{
        echo "$*" | xargs -n1 echo 2>/dev/null | tail -n1
}



print_bug_report_url()
{
    echo "$BUG_REPORT_URL"
}

# allows x86_64/Distro/Version
override_distrib()
{
    [ -n "$DISTRNAMEOVERRIDE" ] || DISTRNAMEOVERRIDE="$1"
    [ -n "$DISTRNAMEOVERRIDE" ] || return

    local name="$(echo "$DISTRNAMEOVERRIDE" | sed -e 's|x86_64/||')"
    [ "$name" = "$DISTRNAMEOVERRIDE" ] && DIST_ARCH="x86" || DIST_ARCH="x86_64"
    DISTRIB_ID="$(echo "$name" | sed -e 's|/.*||')"
    DISTRIB_RELEASE="$(echo "$name" | sed -e 's|.*/||')"
    [ "$DISTRIB_ID" = "$DISTRIB_RELEASE" ] && DISTRIB_RELEASE=''

    VENDOR_ID=''
    PRETTY_NAME="$DISTRIB_ID"
    DISTRO_NAME="$DISTRIB_ID"
    DISTRIB_CODENAME="$DISTRIB_RELEASE"
    DISTRIB_FULL_RELEASE="$DISTRIB_RELEASE"

}

# Translate DISTRIB_ID to vendor name (like %_vendor does or package release name uses), uses VENDOR_ID by default
pkgvendor()
{
    [ "$DISTRIB_ID" = "ALTLinux" ] && echo "alt" && return
    [ "$DISTRIB_ID" = "ALTServer" ] && echo "alt" && return
    [ "$DISTRIB_ID" = "MOC" ] && echo "alt" && return
    [ "$DISTRIB_ID" = "MESh" ] && echo "alt" && return
    [ "$DISTRIB_ID" = "AstraLinuxSE" ] && echo "astra" && return
    [ "$DISTRIB_ID" = "AstraLinuxCE" ] && echo "astra" && return
    [ "$DISTRIB_ID" = "LinuxXP" ] && echo "lxp" && return
    [ "$DISTRIB_ID" = "TinyCoreLinux" ] && echo "tcl" && return
    [ "$DISTRIB_ID" = "VoidLinux" ] && echo "void" && return
    [ "$DISTRIB_ID" = "ManjaroLinux" ] && echo "manjaro" && return
    [ "$DISTRIB_ID" = "OpenSUSE" ] && echo "suse" && return
    [ "$DISTRIB_ID" = "openSUSETumbleweed" ] && echo "suse" && return
    [ "$DISTRIB_ID" = "openSUSELeap" ] && echo "suse" && return
    [ "$DISTRIB_ID" = "UBLinux" ] && echo "ublinux" && return
    [ "$DISTRIB_ID" = "OpenWrt" ] && echo "openwrt" && return
    if [ -n "$VENDOR_ID" ] ; then
        echo "$VENDOR_ID"
        return
    fi
    tolower "$DISTRIB_ID"
}

# TODO: in more appropriate way
#which pkcon 2>/dev/null >/dev/null && info "You can run $ PMTYPE=packagekit epm to use packagekit backend"

# Print package manager (need DISTRIB_ID, DISTRIB_RELEASE vars)
# used in package manager detection via distro name
pkgmanager()
{
local CMD

case $DISTRO_NAME in
    "ALT Atomic")
        echo "apm-rpm" && return
        ;;
esac

case $VENDOR_ID in
    alt)
        echo "apt-rpm" && return
        ;;
    arch|manjaro|ublinux)
        echo "pacman" && return
        ;;
    debian)
        echo "apt-dpkg" && return
        ;;
esac

# FIXME: some problems with multibased distros (Server Edition on CentOS and Desktop Edition on Ubuntu)
case $DISTRIB_ID in
    AlterOS)
        CMD="yum-rpm"
        ;;
    PCLinux)
        CMD="apt-rpm"
        ;;
    Ubuntu|Debian|Mint|OSnovaLinux|Uncom|AstraLinux*|Elbrus|SberOS)
        CMD="apt-dpkg"
        #which aptitude 2>/dev/null >/dev/null && CMD=aptitude-dpkg
        #is_command snappy && CMD=snappy
        ;;
    Solus)
        CMD="eopkg"
        ;;
    PisiLinux)
        CMD="pisi"
        ;;
    Mandriva)
        CMD="urpm-rpm"
        ;;
    ROSA|NAME="OpenMandrivaLx")
        CMD="urpm-rpm"
        is_command yum && CMD="yum-rpm"
        is_command dnf && CMD="dnf-rpm"
        # use dnf since 2020
        #[ "$DISTRIB_ID/$DISTRIB_RELEASE" = "ROSA/2020" ] && CMD="urpm-rpm"
        ;;
    FreeBSD|NetBSD|OpenBSD|Solaris)
        CMD="pkgsrc"
        is_command pkg && CMD=pkgng
        ;;
    Gentoo)
        CMD="emerge"
        ;;
    Redox)
        CMD="redox-pkg"
        ;;
    ArchLinux|ManjaroLinux|UBLinux)
        CMD="pacman"
        ;;
    Fedora|CentOS|OracleLinux|RockyLinux|AlmaLinux|RHEL|RELS|Scientific|GosLinux|Amzn|RedOS|MSVSphere)
        CMD="dnf-rpm"
        is_command dnf || CMD="yum-rpm"
        [ "$DISTRIB_ID/$DISTRIB_RELEASE" = "CentOS/7" ] && CMD="yum-rpm"
        ;;
    Slackware)
        CMD="slackpkg"
        ;;
    SUSE|SLED|SLES|openSUSETumbleweed|openSUSELeap)
        CMD="zypper-rpm"
        ;;
    ForesightLinux|rPathLinux)
        CMD="conary"
        ;;
    Windows)
        is_command winget && echo "winget" && return
        is_command appget && CMD="appget"
        is_command choco && CMD="choco"
        is_command npackdcl && CMD="npackd"
        ;;
    MacOS)
        CMD="homebrew"
        ;;
    OpenWrt)
        CMD="opkg"
        ;;
    GNU/Linux/Guix)
        CMD="guix"
        ;;
    NixOS)
        CMD="nix"
        ;;
    Android)
        CMD="android"
        # TODO: CMD="termux-pkg"
        ;;
    Cygwin)
        CMD="aptcyg"
        ;;
    AlpineLinux)
        CMD="apk"
        ;;
    TinyCoreLinux)
        CMD="tce"
        ;;
    VoidLinux)
        CMD="xbps"
        ;;
    *)
        if is_command "rpm" && [ -s /var/lib/rpm/Name ] || [ -s /var/lib/rpm/rpmdb.sqlite ] ; then
            is_command "apt-get" && [ -d /var/lib/apt ] && echo "apt-rpm" && return
            is_command "zypper" && echo "zypper-rpm" && return
            is_command "dnf" && echo "dnf-rpm" && return
            is_command "yum" && echo "yum-rpm" && return
            is_command "urpmi" && echo "urpm-rpm" && return
        fi

        if is_command "dpkg" && [ -s /var/lib/dpkg/status ] ; then
            is_command "apt" && echo "apt-dpkg" && return
            is_command "apt-get" && echo "apt-dpkg" && return
        fi

        echo "pkgmanager(): We don't support yet DISTRIB_ID $DISTRIB_ID (VENDOR_ID $VENDOR_ID)" >&2
        ;;
esac
if [ "$CMD" = "dnf-rpm" ] && a= dnf --version | grep -qi "dnf5" ; then
    CMD="dnf5-rpm"
fi
echo "$CMD"
}

# Print pkgtype (need DISTRIB_ID var)
pkgtype()
{

    case $VENDOR_ID in
        arch|manjaro)
            echo "pkg.tar.zst" && return
            ;;
        ublinux)
            echo "pkg.tar.zst" && return
            ;;
    esac

# TODO: try use generic names
    case $(pkgvendor) in
        freebsd) echo "tbz" ;;
        sunos) echo "pkg.gz" ;;
        slackware|mopslinux) echo "tgz" ;;
        archlinux|manjaro) echo "pkg.tar.zst" ;;
        ublinux) echo "pkg.tar.zst" ;;
        gentoo) echo "tbz2" ;;
        windows) echo "exe" ;;
        android) echo "apk" ;;
        alpine) echo "apk" ;;
        tinycorelinux) echo "tcz" ;;
        void|voidlinux) echo "xbps" ;;
        openwrt) echo "ipk" ;;
        cygwin) echo "tar.xz" ;;
        solus) echo "eopkg" ;;
        pisilinux) echo "pisi" ;;
        *)
            case $(pkgmanager) in
                pacman)
                    echo "pkg.tar.zst" ;;
                *-dpkg)
                    echo "deb" ;;
                *-rpm)
                    echo "rpm" ;;
                *)
                    echo "" ;;
            esac
    esac
}

print_codename()
{
    echo "$DISTRIB_CODENAME"
}

print_repo_name()
{
    echo "$DISTRIB_CODENAME"
}

get_var()
{
    # get first variable and print it out, drop quotes if exists
    grep -i "^$1 *=" | head -n 1 | sed -e "s/^[^=]*[ \t]*=[ \t]*//" | sed -e "s/^[\'\"]\(.*\)[\'\"]/\1/"
}

# 2010.1 -> 2010
get_major_version()
{
    echo "$1" | sed -e "s/\..*//g"
}

normalize_name()
{
    case "$1" in
        "RED OS")
            echo "RedOS"
            ;;
        "Debian GNU/Linux")
            echo "Debian"
            ;;
        "Liya GNU/Linux")
            echo "LiyaLinux"
            ;;
        "CentOS Linux")
            echo "CentOS"
            ;;
        "Fedora Linux")
            echo "Fedora"
            ;;
        "Pardus GNU/Linux")
            echo "Pardus"
            ;;
        "Red Hat Enterprise Linux Server")
            echo "RHEL"
            ;;
        "Oracle Linux Server")
            echo "OracleLinux"
            ;;
        "ROSA Fresh"*|"ROSA Desktop Fresh"*)
            echo "ROSA"
            ;;
        "ROSA Chrome Desktop")
            echo "ROSA"
            ;;
        "MOS Desktop"|"MOS Panel")
            echo "ROSA"
            ;;
        "ROSA Enterprise Linux Desktop")
            echo "RELS"
            ;;
        "ROSA Enterprise Linux Server")
            echo "RELS"
            ;;
        "SberOS GNU/Linux")
            echo "SberOS"
            ;;
        "uos")
            echo "UOS"
            ;;
        "Void")
            echo "VoidLinux"
            ;;
        *)
            #echo "${1// /}"
            #firstupper "$1" | sed -e "s/ //g" -e 's|(.*||'
            echo "$1" | sed -e "s/ //g" -e 's|(.*||'
            ;;
    esac
}

# 1.2.3.4.5 -> 1
normalize_version1()
{
    echo "$1" | sed -e "s|\..*||"
}

# 1.2.3.4.5 -> 1.2
normalize_version2()
{
    echo "$1" | sed -e "s|^\([^.][^.]*\.[^.][^.]*\)\..*|\1|"
}

# 1.2.3.4.5 -> 1.2.3
normalize_version3()
{
    echo "$1" | sed -e "s|^\([^.][^.]*\.[^.][^.]*\.[^.][^.]*\)\..*|\1|"
}

is_numeric()
{
    echo "$1" | grep -q "^[0-9][0-9]*$"
}


fill_distr_info()
{
# Default values
PRETTY_NAME=""
DISTRIB_ID=""
DISTRIB_RELEASE=""
DISTRIB_FULL_RELEASE=""
DISTRIB_RELEASE_ORIG=""
DISTRIB_CODENAME=""
BUG_REPORT_URL=""
BUILD_ID=""

# Default detection by /etc/os-release
# https://www.freedesktop.org/software/systemd/man/os-release.html
if distro os-release ; then
    # shellcheck disable=SC1090
    . $DISTROFILE
    DISTRO_NAME="$NAME"
    DISTRIB_ID="$(normalize_name "$NAME")"
    DISTRIB_RELEASE_ORIG="$VERSION_ID"
    DISTRIB_RELEASE="$VERSION_ID"
    [ -n "$DISTRIB_RELEASE" ] || DISTRIB_RELEASE="CUR"
    [ "$BUILD_ID" = "rolling" ] && DISTRIB_RELEASE="rolling"
    [ -n "$BUG_REPORT_URL" ] || BUG_REPORT_URL="$HOME_URL"
    # set by os-release:
    #PRETTY_NAME
    VENDOR_ID="$ID"
    DISTRIB_CODENAME="$VERSION_CODENAME"
    case "$VENDOR_ID" in
        ubuntu|reld|rhel|astra|manjaro|ublinux|redos|msvsphere|alteros|rockylinux|almalinux)
            ;;
        ol)
            # Oracle Linux is RHEL based, but has ID_LIKE=fedora
            VENDOR_ID="rhel"
            ;;
        *)
            if [ -n "$ID_LIKE" ] ; then
                # ID_LIKE can be 'rhel centos fedora', use first word
                VENDOR_ID="$(firstword "$ID_LIKE")"
                # use latest word for versions like Fedora has
                if is_numeric "$DISTRIB_RELEASE" && [ "$DISTRIB_RELEASE" -ge 20 ] ; then
                    VENDOR_ID="$(lastword "$ID_LIKE")"
                fi
                if [ "$VENDOR_ID" = "debian" ] && [ -n "$DEBIAN_CODENAME" ] ; then
                    DISTRIB_CODENAME="$DEBIAN_CODENAME"
                fi
            fi
            ;;
    esac
    case "$VENDOR_ID" in
        reld|rhel|msvsphere|alteros|rockylinux|almalinux)
            DISTRIB_RELEASE=$(normalize_version1 "$DISTRIB_RELEASE")
            ;;
    esac
    DISTRIB_FULL_RELEASE="$DISTRIB_RELEASE"

elif distro lsb-release ; then
    DISTRIB_ID=$(cat $DISTROFILE | get_var DISTRIB_ID)
    DISTRO_NAME=$(cat $DISTROFILE | get_var DISTRIB_ID)
    DISTRIB_RELEASE="$(cat $DISTROFILE | get_var DISTRIB_RELEASE)"
    DISTRIB_RELEASE_ORIG="$DISTRIB_RELEASE"
    DISTRIB_FULL_RELEASE="$DISTRIB_RELEASE"
    DISTRIB_CODENAME=$(cat $DISTROFILE | get_var DISTRIB_CODENAME)
    PRETTY_NAME=$(cat $DISTROFILE | get_var DISTRIB_DESCRIPTION)
fi

DISTRIB_RELEASE=$(normalize_version2 "$DISTRIB_RELEASE")
[ -n "$DISTRIB_CODENAME" ] || DISTRIB_CODENAME=$DISTRIB_RELEASE

case "$VENDOR_ID" in
    "altlinux")
        VENDOR_ID="alt"
esac

case "$VENDOR_ID" in
    "alt")
        # 2.4.5.99 -> 2
        DISTRIB_RELEASE=$(normalize_version1 "$DISTRIB_RELEASE_ORIG")
        case "$DISTRIB_ID" in
            "ALTServer"|"ALTSPWorkstation"|"Sisyphus")
                ;;
            *)
                DISTRIB_ID="ALTLinux"
                ;;
        esac
        ;;
    "astra")
        DISTRIB_RELEASE=$(normalize_version2 "$DISTRIB_RELEASE_ORIG" | sed -e 's|_.*||')
        DISTRIB_FULL_RELEASE=$(normalize_version3 "$DISTRIB_RELEASE_ORIG" | sed -e 's|_.*||')
        if [ "$VARIANT" = "orel" ] || [ "$VARIANT" = "Orel" ] ; then
            DISTRIB_ID="AstraLinuxCE"
        else
            DISTRIB_ID="AstraLinuxSE"
        fi
        if [ "$DISTRIB_ID" = "AstraLinuxSE" ] ; then
            local fr="$(cat /etc/astra_version 2>/dev/null)"
            [ -n "$fr" ] && echo "$fr" | grep -q "$DISTRIB_RELEASE" && DISTRIB_FULL_RELEASE="$fr"
        fi
        ;;
    "fedora")
        DISTRIB_ID="Fedora"
        ;;
esac

case "$DISTRIB_ID" in
    "ALTLinux")
        echo "$VERSION" | grep -q "c9\.* branch" && DISTRIB_RELEASE="c9"
        if echo "$VERSION" | grep -q -E "c[0-9]+f[1-9] branch" ; then
            DISTRIB_RELEASE="$(echo "$VERSION" | sed 's| branch||')"
        fi
        DISTRIB_CODENAME="$DISTRIB_RELEASE"
        # Ximper Linux is based on ALT Sisyphus regardless of its product
        # version (for example, VERSION_ID=1.0 must not become p1).
        if [ "$DISTRO_NAME" = "Etersoft Ximper" ] ; then
            DISTRIB_RELEASE="Sisyphus"
            DISTRIB_CODENAME="$DISTRIB_RELEASE"
        # ALT_BRANCH_ID identifies the package repository branch and is more
        # precise than deriving it from the product version (10.2.1 -> p10).
        elif [ -n "$ALT_BRANCH_ID" ] ; then
            if [ "$ALT_BRANCH_ID" = "sisyphus" ] ; then
                DISTRIB_RELEASE="Sisyphus"
                DISTRIB_FULL_RELEASE="$DISTRIB_RELEASE"
            else
                DISTRIB_RELEASE="$ALT_BRANCH_ID"
            fi
            DISTRIB_CODENAME="$DISTRIB_RELEASE"
        # FIXME: fast hack for fallback: 10.1 -> p10 for old /etc/os-release
        elif echo "$DISTRIB_RELEASE" | grep -q "^0" ; then
            DISTRIB_RELEASE="Sisyphus"
            DISTRIB_CODENAME="$DISTRIB_RELEASE"
        elif echo "$DISTRIB_RELEASE" | grep -q "^[0-9]" && echo "$DISTRIB_RELEASE" | grep -q -v "[0-9][0-9][0-9]"  ; then
            DISTRIB_CODENAME="$(echo p$DISTRIB_RELEASE | sed -e 's|\..*||')"
            # TODO: change p10 to 10
            DISTRIB_RELEASE="$DISTRIB_CODENAME"
        fi
        ;;
    "ALTServer")
        DISTRIB_ID="ALTLinux"
        DISTRIB_CODENAME="$(echo p$DISTRIB_RELEASE | sed -e 's|\..*||')"
        # TODO: change p10 to 10
        DISTRIB_RELEASE="$DISTRIB_CODENAME"
        ;;
    "ALTSPWorkstation")
        DISTRIB_ID="ALTLinux"
        case "$DISTRIB_RELEASE_ORIG" in
            8.0|8.1)
                DISTRIB_RELEASE="c8"
                ;;
            8.2|8.3)
                DISTRIB_RELEASE="c9f1"
            ;;
            8.4)
                DISTRIB_RELEASE="c9f2"
            ;;
            8.*)
                DISTRIB_RELEASE="c9f3"
            ;;
        esac
        [ -n "$ALT_BRANCH_ID" ] && DISTRIB_RELEASE="$ALT_BRANCH_ID"
        DISTRIB_CODENAME="$DISTRIB_RELEASE"
#        DISTRIB_RELEASE=$(echo $DISTRIB_RELEASE | sed -e "s/\..*//g")
        ;;
    "Sisyphus")
        DISTRIB_ID="ALTLinux"
        DISTRIB_RELEASE="Sisyphus"
        DISTRIB_CODENAME="$DISTRIB_RELEASE"
        ;;
    "LinuxMint"|"LMDE")
        DISTRIB_RELEASE=$(normalize_version1 "$DISTRIB_RELEASE_ORIG")
        ;;
    "SberOS")
        DISTRIB_RELEASE="Rolling"
        DISTRIB_CODENAME="rolling"
        ;;
    "ROSA"|"MOSDesktop"|"MOSPanel")
        DISTRIB_FULL_RELEASE="$DISTRIB_CODENAME"
        DISTRIB_CODENAME="$DISTRIB_RELEASE"
        ;;
    "OpenMandrivaLx")
        echo "$PRETTY_NAME" | grep -q "Cooker" && DISTRIB_RELEASE="Cooker"
        echo "$PRETTY_NAME" | grep -q "Rolling" && DISTRIB_RELEASE="Rolling"
        ;;
esac


[ -n "$DISTRIB_ID" ] && [ -n "$DISTRIB_RELEASE" ] && return


# check via obsoleted ways

# ALT Linux based
if distro altlinux-release ; then
    DISTRIB_ID="ALTLinux"
    # FIXME: fast hack for fallback: 10 -> p10 for /etc/os-release
    DISTRIB_RELEASE="$(echo p$DISTRIB_RELEASE | sed -e 's|\..*||' -e 's|^pp|p|')"
    if has Sisyphus ; then DISTRIB_RELEASE="Sisyphus"
    elif has "ALT p10.* p10 " ; then DISTRIB_RELEASE="p10"
    elif has "ALTServer 10." ; then DISTRIB_RELEASE="p10"
    elif has "ALTServer 9." ; then DISTRIB_RELEASE="p9"
    elif has "ALT c10.* c10 " ; then DISTRIB_RELEASE="c10"
    elif has "ALT p9.* p9 " ; then DISTRIB_RELEASE="p9"
    elif has "ALT 9 SP " ; then DISTRIB_RELEASE="c9"
    elif has "ALT c9f1" ; then DISTRIB_RELEASE="c9f1"
    elif has "ALT MED72 " ; then DISTRIB_RELEASE="p8"
    elif has "ALT 8 SP " ; then DISTRIB_RELEASE="c8"
    elif has "ALT c8.2 " ; then DISTRIB_RELEASE="c8.2"
    elif has "ALT c8.1 " ; then DISTRIB_RELEASE="c8.1"
    elif has "ALT c8 " ; then DISTRIB_RELEASE="c8"
    elif has "ALT .*8.[0-9]" ; then DISTRIB_RELEASE="p8"
    elif has "Simply Linux 10." ; then DISTRIB_RELEASE="p10"
    elif has "Simply Linux 9." ; then DISTRIB_RELEASE="p9"
    elif has "Simply Linux 8." ; then DISTRIB_RELEASE="p8"
    elif has "Simply Linux 7." ; then DISTRIB_RELEASE="p7"
    elif has "Simply Linux 6." ; then DISTRIB_RELEASE="p6"
    elif has "ALT Linux p8"  ; then DISTRIB_RELEASE="p8"
    elif has "ALT Linux 8." ; then DISTRIB_RELEASE="p8"
    elif has "ALT Linux p7"  ; then DISTRIB_RELEASE="p7"
    elif has "ALT Linux 7." ; then DISTRIB_RELEASE="p7"
    elif has "ALT Linux t7." ; then DISTRIB_RELEASE="t7"
    elif has "ALT Linux 6." ; then DISTRIB_RELEASE="p6"
    elif has "ALT Linux p6"  ; then DISTRIB_RELEASE="p6"
    elif has "ALT Linux p5"  ; then DISTRIB_RELEASE="p5"
    elif has "ALT Linux 5.1" ; then DISTRIB_RELEASE="5.1"
    elif has "ALT Linux 5.0" ; then DISTRIB_RELEASE="5.0"
    elif has "ALT Linux 4.1" ; then DISTRIB_RELEASE="4.1"
    elif has "ALT Linux 4.0" ; then DISTRIB_RELEASE="4.0"
    elif has "starter kit"   ; then DISTRIB_RELEASE="Sisyphus"
    elif has Citron   ; then DISTRIB_RELEASE="2.4"
    fi
    PRETTY_NAME="$(cat /etc/altlinux-release)"
    DISTRIB_CODENAME="$DISTRIB_RELEASE"
    DISTRO_NAME="$DISTRIB_ID"
    DISTRIB_FULL_RELEASE="$DISTRIB_RELEASE"

elif distro gentoo-release ; then
    DISTRIB_ID="Gentoo"
    MAKEPROFILE=$(readlink $ROOTDIR/etc/portage/make.profile 2>/dev/null) || MAKEPROFILE=$(readlink $ROOTDIR/etc/make.profile)
    DISTRIB_RELEASE=$(basename $MAKEPROFILE)
    echo $DISTRIB_RELEASE | grep -q "[0-9]" || DISTRIB_RELEASE=$(basename "$(dirname $MAKEPROFILE)") #"

elif distro slackware-version ; then
    DISTRIB_ID="Slackware"
    DISTRIB_RELEASE="$(grep -Eo '[0-9]+\.[0-9]+' $DISTROFILE)"

elif distro os-release && is_command tce-ab ; then
    # shellcheck disable=SC1090
    . $ROOTDIR/etc/os-release
    DISTRIB_ID="TinyCoreLinux"
    DISTRIB_RELEASE="$VERSION_ID"

elif distro os-release && is_command xbps-query ; then
    # shellcheck disable=SC1090
    . $ROOTDIR/etc/os-release
    DISTRIB_ID="VoidLinux"
    DISTRIB_RELEASE="Live"

# TODO: use standart /etc/os-release or lsb
elif distro arch-release ; then
    DISTRIB_ID="ArchLinux"
    DISTRIB_RELEASE="rolling"

# Elbrus
elif distro mcst_version ; then
    DISTRIB_ID="MCST"
    DISTRIB_RELEASE=$(cat "$DISTROFILE" | grep "release" | sed -e "s|.*release \([0-9]*\).*|\1|g") #"

# OpenWrt
elif distro openwrt_release ; then
    . $DISTROFILE
    DISTRIB_RELEASE=$(cat $ROOTDIR/etc/openwrt_version)

# Debian based
elif distro debian_version ; then
    DISTRIB_ID="Debian"
    DISTRIB_RELEASE=$(cat $DISTROFILE | sed -e "s/\..*//g")


# SUSE based
elif distro SuSe-release || distro SuSE-release ; then
    DISTRIB_ID="SUSE"
    DISTRIB_RELEASE=$(cat "$DISTROFILE" | grep "VERSION" | sed -e "s|^VERSION = ||g")
    if   has "SUSE Linux Enterprise Desktop" ; then
        DISTRIB_ID="SLED"
    elif has "SUSE Linux Enterprise Server" ; then
        DISTRIB_ID="SLES"
    fi

elif distro redox-release ; then
    DISTRIB_ID="Redox"
    DISTRIB_RELEASE=$(cat $DISTROFILE)

# fixme: can we detect by some file?
elif [ "$(uname)" = "FreeBSD" ] ; then
    DISTRIB_ID="FreeBSD"
    UNAME=$(uname -r)
    DISTRIB_RELEASE=$(echo "$UNAME" | grep RELEASE | sed -e "s|\([0-9]\.[0-9]\)-RELEASE|\1|g") #"

# fixme: can we detect by some file?
elif [ "$(uname)" = "SunOS" ] ; then
    DISTRIB_ID="SunOS"
    DISTRIB_RELEASE=$(uname -r)

# fixme: can we detect by some file?
elif [ "$(uname -s 2>/dev/null)" = "Darwin" ] ; then
    DISTRIB_ID="MacOS"
    DISTRIB_RELEASE=$(uname -r)

# fixme: move to up
elif [ "$(uname)" = "Linux" ] && is_command guix ; then
    DISTRIB_ID="GNU/Linux/Guix"
    DISTRIB_RELEASE=$(uname -r)

# fixme: move to up
elif [ "$(uname)" = "Linux" ] && [ -x $ROOTDIR/system/bin/getprop ] ; then
    DISTRIB_ID="Android"
    DISTRIB_RELEASE=$(a='' getprop | awk -F": " '/system.build.version.release\]/ { print $2 }' | tr -d '[]' | head -n1)
    [ -n "$DISTRIB_RELEASE" ] || DISTRIB_RELEASE=$(a='' getprop | awk -F": " '/build.version.release/ { print $2 }' | tr -d '[]' | head -n1)

elif [ "$(uname -o 2>/dev/null)" = "Cygwin" ] ; then
        DISTRIB_ID="Cygwin"
        DISTRIB_RELEASE="all"
fi

}

get_uname()
{
    tolower "$(uname $1)" | tr -d " \t\r\n"
}

get_glibc_version()
{
    for i in /lib/x86_64-linux-gnu /lib64 /lib/i386-linux-gnu /lib ; do
        [ -x "$ROOTDIR$i/libc.so.6" ] && $ROOTDIR$i/libc.so.6 | head -n1 | grep "version" | sed -e 's|.*version ||' -e 's|\.$||' && return
    done
}

get_base_os_name()
{
local DIST_OS
# Resolve the os
DIST_OS="$(get_uname -s)"
case "$DIST_OS" in
    'sunos')
        DIST_OS="solaris"
        ;;
    'hp-ux' | 'hp-ux64')
        DIST_OS="hpux"
        ;;
    'darwin' | 'oarwin')
        DIST_OS="macosx"
        ;;
    'unix_sv')
        DIST_OS="unixware"
        ;;
    'freebsd' | 'openbsd' | 'netbsd')
        DIST_OS="freebsd"
        ;;
    'Redox')
        DIST_OS="redox"
        ;;
esac
echo "$DIST_OS"
}


get_arch()
{
[ -n "$DIST_ARCH" ] && return 0
# Resolve the architecture
DIST_ARCH="$(get_uname -m)"
case "$DIST_ARCH" in
    'ia32' | 'i386' | 'i486' | 'i586' | 'i686')
        DIST_ARCH="x86"
        ;;
    'amd64' | 'x86_64')
        DIST_ARCH="x86_64"
        ;;
    'ia64' | 'ia-64')
        DIST_ARCH="ia64"
        ;;
    'ip27' | 'mips')
        DIST_ARCH="mips"
        ;;
    'powermacintosh' | 'power' | 'powerpc' | 'power_pc' | 'ppc64')
        DIST_ARCH="ppc"
        ;;
    'pa_risc' | 'pa-risc')
        DIST_ARCH="parisc"
        ;;
    'sun4u' | 'sparcv9')
        DIST_ARCH="sparc"
        ;;
    '9000/800')
        DIST_ARCH="parisc"
        ;;
    'arm64' | 'aarch64')
        DIST_ARCH='aarch64'
        ;;
    armv7*)
        # TODO: use uname only
        # uses binutils package
        if is_command readelf && [ -z "$(a='' readelf -A /proc/self/exe | grep Tag_ABI_VFP_args)" ] ; then
            DIST_ARCH="armel"
        else
            DIST_ARCH="armhf"
        fi
        ;;
esac
echo "$DIST_ARCH"
}

get_debian_arch()
{
    local arch="$1"
    [ -n "$arch" ] || arch="$(get_arch)"
    case $arch in
    'x86')
        arch='i386' ;;
    'x86_64')
        arch='amd64' ;;
    'aarch64')
        arch='arm64' ;;
    'armhf')
        arch='armv7l' ;;
    esac
    echo "$arch"
}

get_arch_arch()
{
    local arch
    local arch="$1"
    [ -n "$arch" ] || arch="$(get_arch)"
    case $arch in
        'x86_64')
            arch='x64' ;;
    esac
    echo "$arch"
}

get_distro_arch()
{
    local arch="$(get_arch)"
    case "$(pkgtype)" in
        rpm)
            case $arch in
            'x86')
                arch='i586' ;;
            esac
            ;;
        deb)
            get_debian_arch
            return
            ;;
    esac
    case "$(pkgmanager)" in
        pacman)
            get_arch_arch
            return
            ;;
    esac
    echo "$arch"
}

get_bit_size()
{
local DIST_BIT

DIST_BIT="$(a= getconf LONG_BIT 2>/dev/null)"
if [ -n "$DIST_BIT" ] ; then
    echo "$DIST_BIT"
    return
fi

# Try detect arch size by arch name
case "$(get_uname -m)" in
    'amd64' | 'ia64' | 'x86_64' | 'ppc64')
        DIST_BIT="64"
        ;;
    'aarch64')
        DIST_BIT="64"
        ;;
    'e2k')
        DIST_BIT="64"
        ;;
#    'pa_risc' | 'pa-risc') # Are some of these 64bit? Least not all...
#       BIT="64"
#        ;;
    'sun4u' | 'sparcv9') # Are all sparcs 64?
        DIST_BIT="64"
        ;;
#    '9000/800')
#       DIST_BIT="64"
#        ;;
    *) # In any other case default to 32
        DIST_BIT="32"
        ;;
esac
echo "$DIST_BIT"
}

# TODO: check before calc
get_memory_size()
{
    local detected=""
    local divider="1"
    local DIST_OS="$(get_base_os_name)"
    case "$DIST_OS" in
        macosx)
            detected="$(a='' sysctl hw.memsize | sed 's/hw.memsize: //')"
            divider="1024/1024"
            ;;
        freebsd)
            detected="$(a='' sysctl hw.physmem | sed 's/hw.physmem: //')"
            divider="1024/1024"
            ;;
        linux)
            detected="$(cat /proc/meminfo 2>/dev/null | grep 'MemTotal' | awk '{print $2}')"
            divider="1024"
            ;;
        solaris)
            detected=$(a='' prtconf | grep Memory | sed -e "s|Memory size: \([0-9][0-9]*\) Megabyte.*|\1|") #"
            divider="1"
            ;;
#        *)
#            fatal "Unsupported OS $DIST_OS"
    esac

    [ -n "$detected" ] || detected=0
    echo "$(($detected/$divider))"
}

print_name_version()
{
    [ -n "$DISTRIB_RELEASE" ] && echo $DISTRIB_ID/$DISTRIB_RELEASE || echo $DISTRIB_ID
}

get_core_count()
{
    local detected=""
    local DIST_OS="$(get_base_os_name)"
    case "$DIST_OS" in
        macos|freebsd)
            detected=$(a= sysctl hw.ncpu | awk '{print $2}')
            ;;
        linux)
            detected=$(grep -c "^processor" /proc/cpuinfo)
            ;;
        solaris)
            detected=$(a= prtconf | grep -c 'cpu[^s]')
            ;;
        aix)
            detected=$(a= lsdev -Cc processor -S A | wc -l)
            ;;
#        *)
#            fatal "Unsupported OS $DIST_OS"
    esac

    [ -n "$detected" ] || detected=0
    echo $detected
}

get_proc_core_mhz()
{
    LC_ALL=C awk -F: '/^cpu MHz[[:space:]]*:/ && $2 + 0 > 0 { printf "%d\n", $2; exit }' "$ROOTDIR/proc/cpuinfo" 2>/dev/null
}

# CPUFreq attributes are in kHz. Missing/zero values do not mean 0 MHz.
get_cpufreq_mhz()
{
    LC_ALL=C awk 'NF == 1 && $1 ~ /^[0-9]+$/ && $1 + 0 > 0 { printf "%.3f\n", $1 / 1000; exit }' "$1" 2>/dev/null | sed 's/0*$//; s/\.$//'
}

get_cpufreq_info()
{
    local policy cpus current maximum separator="" found=""
    for policy in "$ROOTDIR"/sys/devices/system/cpu/cpufreq/policy* ; do
        [ -d "$policy" ] || continue
        current="$(get_cpufreq_mhz "$policy/scaling_cur_freq")"
        maximum="$(get_cpufreq_mhz "$policy/cpuinfo_max_freq")"
        [ -n "$current$maximum" ] || continue
        cpus="$(cat "$policy/related_cpus" 2>/dev/null | awk '{$1=$1; print}')"
        [ -z "$cpus" ] || cpus=" (CPUs $cpus)"
        current="${current:+$current MHz}"
        maximum="${maximum:+$maximum MHz}"
        printf '%s%s%s: current %s, max %s' "$separator" "${policy##*/}" "$cpus" "${current:-unknown}" "${maximum:-unknown}"
        separator="; "
        found=1
    done
    [ -n "$found" ]
}

get_core_mhz()
{
    local detected="$(get_proc_core_mhz)"
    # Keep the historical numeric output where /proc/cpuinfo supplies MHz.
    [ -z "$detected" ] || { echo "$detected"; return; }
    get_cpufreq_info || printf 'unknown'
    echo
}

get_cpu_frequency_info()
{
    local detected="$(get_proc_core_mhz)"
    if [ -n "$detected" ] ; then
        echo "$detected MHz"
    else
        get_cpufreq_info || printf 'unknown'
        echo
    fi
}


get_virt()
{
    local VIRT
    if is_command systemd-detect-virt ; then
        VIRT="$(a='' systemd-detect-virt)"
        [ "$VIRT" = "none" ] && echo "(host system)" && return
        [ -z "$VIRT" ] && echo "(unknown)" && return
        echo "$VIRT" && return
    fi

    if [ "$UID" = 0 ] ; then
        if grep -q "docker" /proc/1/environ; then
            echo "docker" && return
        elif grep -q "lxc" /proc/1/environ; then
            echo "lxc" && return
        elif grep -q "libpod" /proc/1/environ; then
            echo "podman" && return
        fi
    fi

    # TODO: use virt-what under root

    # inspired by virt_what
    if [ -d "/proc/vz" -a ! -d "/proc/bc" ]; then
        echo "openvz" && return
    fi

    if [ -r "/sys/bus/xen" ] ; then
        echo "xen" && return
    fi

    # use util-linux
    if LC_ALL=C a= lscpu 2>/dev/null | grep "Hypervisor vendor:" | grep -q "KVM" ; then
        echo "kvm" && return
    fi

    echo "(unknown)"
    # TODO: check for openvz
}

get_init_process_name()
{
    [ ! -f /proc/1/comm ] && echo "(unknown)" && return 1
    cat /proc/1/comm | head -n1
    #ps --no-headers -o comm 1
}

# https://unix.stackexchange.com/questions/196166/how-to-find-out-if-a-system-uses-sysv-upstart-or-systemd-initsystem
get_service_manager()
{
    [ -d /run/systemd/system ] && echo "systemd" && return
    # TODO
    #[ -d /usr/share/upstart ] && echo "upstart" && return
    is_command systemctl && [ "$(get_init_process_name)" = 'systemd' ] && echo "systemd" && return
    [ -d /etc/init.d ] && echo "sysvinit" && return
    get_init_process_name
}

filter_duplicated_words()
{
    echo "$*" | xargs -n1 echo | uniq | xargs -n100 echo
}

print_pretty_name()
{
    if [ -z "$PRETTY_NAME" ] ; then
        PRETTY_NAME="$DISTRIB_ID $DISTRIB_RELEASE"
    fi

    if ! echo "$PRETTY_NAME" | grep -q "$DISTRIB_FULL_RELEASE" ; then
        PRETTY_NAME="$PRETTY_NAME ($DISTRIB_FULL_RELEASE)"
    fi

    if ! echo "$PRETTY_NAME" | grep -q "$DISTRIB_RELEASE" ; then
        PRETTY_NAME="$PRETTY_NAME ($DISTRIB_RELEASE)"
    fi

    echo "$(filter_duplicated_words "$PRETTY_NAME")"
}

print_total_info()
{
local orig=''
[ -n "$BUILD_ID" ] && [ "$DISTRIB_FULL_RELEASE" != "$BUILD_ID" ] && orig=" (orig. $BUILD_ID)"
local EV=''
[ -n "$EPMVERSION" ] && EV="(EPM version $EPMVERSION) "
cat <<EOF
distro_info v$PROGVERSION $EV: Copyright © 2007-2026 Etersoft

                       Pretty name (--pretty): $(print_pretty_name)
           (--distro-name / --distro-version): $DISTRO_NAME / $DISTRIB_FULL_RELEASE$orig
         Base distro name (-d) / version (-v): $(print_name_version)
     Vendor distro name (-s) / Repo name (-r): $(pkgvendor) / $(print_repo_name)
                 Package manager/type (-g/-p): $(pkgmanager) / $(pkgtype)
            Base OS name (-o) / CPU arch (-a): $(get_base_os_name) $(get_arch)
                 CPU norm register size  (-b): $(get_bit_size) bit
                          Virtualization (-i): $(get_virt)
                        CPU Cores/MHz (-c/-z): $(get_core_count) / $(get_cpu_frequency_info)
                      System memory size (-m): $(get_memory_size) MiB
                 Running service manager (-y): $(get_service_manager)
            Bug report URL (--bug-report-url): $(print_bug_report_url)

(run with -h to get help)
EOF
}

print_help()
{
    echo "distro_info v$PROGVERSION - distro information retriever"
    echo "Usage: distro_info [options] [SystemName/Version]"
    echo "Options:"
    echo " -h | --help            - this help"
    echo " -a                     - print hardware architecture (use --distro-arch for distro depended arch name or --debian-arch for Debian style)"
    echo " -b                     - print size of arch bit (32/64)"
    echo " -c                     - print number of CPU cores"
    echo " -i                     - print virtualization type"
    echo " -m                     - print system memory size (in MB)"
    echo " -y|--service-manager   - print running service manager"
    echo " -z                     - print current CPU MHz (CPUFreq domains if unavailable in /proc/cpuinfo)"
    echo " --glibc-version        - print system glibc version"
    echo
    echo " -d|--base-distro-name  - print distro id (short distro name)"
    echo " -e                     - print full name of distro with version"
    echo " -o | --os-name         - print base OS name"
    echo " -p | --package-type    - print type of the packaging system (f.i., apt-dpkg)"
    echo " -g                     - print name of the packaging system (f.i., deb)"
    echo " -s|-n|--vendor-name    - print name of the distro family (vendor name) (ubuntu for all Ubuntu family, alt for all ALT family) (see _vendor macros in rpm)"
    echo " --pretty|--pretty-name - print pretty distro name"
    echo " -v | --base-version    - print version of the distro"
    echo " --distro-name          - print distro name"
    echo " --distro-version       - print full version of the distro"
    echo " --full-version         - print full version of the distro"
    echo " --codename (obsoleted) - print distro codename (f.i., focal for Ubuntu 20.04)"
    echo " -r|--repo-name         - print repository name (f.i., focal for Ubuntu 20.04)"
    echo " --build-id             - print a string uniquely identifying the system image originally used as the installation base"
    echo " -V                     - print the utility version"
    echo "Run without args to print all information."
}

# print code for eval with names for eepm
print_eepm_env()
{
cat <<EOF
# -d | --base-distro-name
export DISTRNAME="$(echo $DISTRIB_ID)"
# --distro-name
export FULLDISTRNAME="$(echo "$DISTRO_NAME")"
# -v | --base-version
export DISTRVERSION="$(echo "$DISTRIB_RELEASE")"
# distro dependent arch
export DISTRARCH="$(get_distro_arch)"
# -s | --vendor-name
export BASEDISTRNAME=$(pkgvendor)
# --repo-name
export DISTRREPONAME=$(print_repo_name)

# -a
export SYSTEMARCH="$(get_arch)"
# -y | --service-manager
export DISTRCONTROL="$(get_service_manager)"
# -g
export PMTYPE="$(pkgmanager)"
# -p | --package-type
export PKGFORMAT=$(pkgtype)
# -m
export DISTRMEMORY="$(get_memory_size)"

# TODO: remove?
PKGVENDOR=$(pkgvendor)
RPMVENDOR=$(pkgvendor)

EOF

}

override_distrib "$DISTRNAMEOVERRIDE"

if [ -n "$*" ] ; then
    eval lastarg=\${$#}
    case "$lastarg" in
        -*)
            ;;
        *)
            override_distrib "$lastarg"
            # drop last arg
            set -- "${@:1:$(($#-1))}"
            ;;
    esac
fi

# if without override
if [ -z "$DISTRIB_ID" ] ; then
    fill_distr_info
    [ -n "$DISTRIB_ID" ] || DISTRIB_ID="Generic"
fi

if [ -z "$1" ] ; then
    print_total_info
    return
fi

while [ -n "$1" ] ; do
case "$1" in
    -h|--help)
        print_help
        exit 0
        ;;
    -p|--package-type)
        pkgtype
        ;;
    -g)
        pkgmanager
        ;;
    --pretty|--pretty-name)
        print_pretty_name
        ;;
    --distro-arch)
        get_distro_arch
        ;;
    --debian-arch)
        get_debian_arch
        ;;
    --arch-arch)
        get_arch_arch
        ;;
    --glibc-version)
        get_glibc_version
        ;;
    -d|--base-distro-name)
        echo $DISTRIB_ID
        ;;
    --distro-name)
        echo $DISTRO_NAME
        ;;
    --codename)
        print_codename
        ;;
    -a)
        if [ -n "$DIST_ARCH" ] ; then
            echo "$DIST_ARCH"
        else
            get_arch
        fi
        ;;
    -b)
        get_bit_size
        ;;
    -c)
        get_core_count
        ;;
    -z)
        get_core_mhz
        ;;
    -i)
        get_virt
        ;;
    -m)
        get_memory_size
        ;;
    -o|--os-name)
        get_base_os_name
        ;;
    -r|--repo-name)
        print_repo_name
        ;;
    --build-id)
        echo "$BUILD_ID"
        ;;
    -v|--base-version)
        echo "$DISTRIB_RELEASE"
        ;;
    --full-version|--distro-version)
        echo "$DISTRIB_FULL_RELEASE"
        ;;
    --bug-report-url)
        print_bug_report_url
        ;;
    -s|-n|--vendor-name)
        pkgvendor
        ;;
    -y|--service-manager)
        get_service_manager
        ;;
    -V)
        echo "$PROGVERSION"
        ;;
    -e)
        print_name_version
        ;;
    --print-eepm-env)
        print_eepm_env
        exit 0
        ;;
    -*)
        echo "Unsupported option $1" >&2
        # print empty line in any case
        echo
        exit 1
        ;;
esac
shift
done
}
################# end of incorporated bin/distr_info #################


################# incorporate bin/tools_eget #################
internal_tools_eget()
{

# eget - simply shell on wget for loading directories over http (wget does not support wildcard for http)
# Use:
# eget http://ftp.altlinux.ru/pub/security/ssl/*
#
# Copyright (C) 2014-2014, 2016, 2020, 2022, 2025  Etersoft
# Copyright (C) 2014 Daniil Mikhailov <danil@etersoft.ru>
# Copyright (C) 2016-2017, 2020, 2022, 2025 Vitaly Lipatov <lav@etersoft.ru>
#
# This program is free software: you can redistribute it and/or modify
# it under the terms of the GNU Affero General Public License as published by
# the Free Software Foundation, either version 3 of the License, or
# (at your option) any later version.
#
# This program is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
# GNU Affero General Public License for more details.
#
# You should have received a copy of the GNU Affero General Public License
# along with this program. If not, see <http://www.gnu.org/licenses/>.
#

init_eget()
{
CMDSHELL="/bin/sh"
case "$0" in
    /dev/stdin|sh)
        PROGDIR=""
        PROGNAME=""
        ;;
    */*)
        PROGDIR="${0%/*}"
        PROGNAME="${0##*/}"
        ;;
    *)
        PROGDIR="$(pwd)"
        PROGNAME="$0"
        ;;
esac
}



fatal()
{
    echo "FATAL: $*" >&2
    exit 1
}

info()
{
    [ -n "$quiet" ] && return
    echo "$*" >&2
}

eget()
{
	if [ -n "$EPMMODE" ] ; then
		# if embedded in epm
		(unset EGET_IPFS_GATEWAY; unset EGET_IPFS_API ; unset EGET_IPFS_DB ; EGET_BACKEND=$ORIG_EGET_BACKEND internal_tools_eget "$@" )
		return
	fi

	[ -n "$PROGNAME" ] || fatal "pipe mode is not supported"

	local bashopt=''
	#[ -n "$verbose" ] && bashopt='-x'

	(unset EGET_IPFS_GATEWAY; unset EGET_IPFS_API ; unset EGET_IPFS_DB ; EGET_BACKEND=$ORIG_EGET_BACKEND $CMDSHELL $bashopt $PROGDIR/$PROGNAME "$@" )
}


# copied from eepm project

# copied from /etc/init.d/outformat (ALT Linux)
isatty()
{
	# Set a sane TERM required for tput
	[ -n "$TERM" ] || TERM=dumb
	export TERM
	test -t 1
}

isatty2()
{
	# check stderr
	test -t 2
}


check_tty()
{
	isatty || return
	is_command tput >/dev/null 2>/dev/null || return
	# FreeBSD does not support tput -S
	echo | a= tput -S >/dev/null 2>/dev/null || return
	export USETTY="tput -S"
}

: ${BLACK:=0} ${RED:=1} ${GREEN:=2} ${YELLOW:=3} ${BLUE:=4} ${MAGENTA:=5} ${CYAN:=6} ${WHITE:=7}

set_boldcolor()
{
	[ -n "$USETTY" ] || return
	{
		echo bold
		echo setaf $1
	} | $USETTY
}

set_color()
{
	[ -n "$USETTY" ] || return
	{
		echo setaf $1
	} | $USETTY
}

restore_color()
{
	[ -n "$USETTY" ] || return
	{
		echo op; # set Original color Pair.
		echo sgr0; # turn off all special graphics mode (bold in our case).
	} | $USETTY
}


echover()
{
    [ -n "$verbose" ] || return
    echo "$*" >&2
}

# Print command line and run command line
showcmd()
{
	if [ -z "$quiet" ] ; then
		set_boldcolor $GREEN
		local PROMTSIG="\$"
		[ "$UID" = 0 ] && PROMTSIG="#"
		echo " $PROMTSIG $@"
		restore_color
	fi >&2
}

# Print command line and run command line
docmd()
{
	showcmd "$@"
	"$@"
}

verdocmd()
{
	[ -n "$verbose" ] && showcmd "$@"
	"$@"
}


# copied from epm

# detect bash
is_bash()
{
    [ -n "$BASH_VERSION" ]
}

# print a path to the command if exists in $PATH
if is_bash ; then
print_command_path()
{
    type -fpP -- "$1" 2>/dev/null
}
else
print_command_path()
{
    command -v -- "$1" 2>/dev/null
}
fi

# check if <arg> is a real command
is_command()
{
    print_command_path "$1" >/dev/null
}

# add realpath if missed
if ! is_command realpath ; then
realpath()
{
    [ -n "$*" ] || return
    readlink -f "$@"
}
fi


# check man glob
filter_glob()
{
	[ -z "$1" ] && cat && return
	# translate glob to regexp
	grep "$(echo "$1" | sed -e 's|\.|\\.|g' -e 's|\*|.*|g' )$"
}

filter_order()
{
    if [ -n "$SECONDLATEST" ] ; then
        sort -V | tail -n2 | head -n1
        return
    fi
    [ -z "$LATEST" ] && cat && return
    sort -V | tail -n1
}

have_end_slash_or_php_parametr()
{
    case "$1" in
        */) return 0 ;;
        *.php|*.php\?*) return 0 ;;
    esac
    return 1
}

is_abs_path()
{
    case "$1" in /*) return 0 ;; esac
    return 1
}

is_fileurl()
{
    is_abs_path "$1" && return
    case "$1" in file:/*) return 0 ;; esac
    return 1
}

path_from_url()
{
    echo "$1" | sed -e 's|^file://*|/|'
}

is_url()
{
    case "$1" in file:/*|http:/*|https:/*|ftp:/*|ftps:/*|ipfs:/*) return 0 ;; esac
    return 1
}

is_strange_url()
{
    local URL="$1"
    is_url "$URL" || return
    #case "$URL" in *.deb\?*|*.rpm\?*|*.zip\?*) return 1 ;; esac
    case "$URL" in *"?"*|*"&"*) return 0 ;; esac
    return 1
}

# A downloaded package/binary is never HTML. If we got an HTML page the server
# most likely redirected to a landing/error page - reject it and do not cache.
is_html_file()
{
    LANG=C head -c 1024 "$1" 2>/dev/null \
        | grep -qiE '<!doctype html|<html[ >]|<head[ >]'
}

is_ipfs_hash()
{
    # CIDv0: starts with Qm, 46 chars, alphanumeric only
    case "$1" in Qm*) ;; *) return 1 ;; esac
    case "$1" in *[!A-Za-z0-9]*) return 1 ;; esac
    # TODO: CIDv1 support, see https://github.com/multiformats/cid
    [ "${#1}" = 46 ]
}

is_ipfsurl()
{
    is_ipfs_hash "$1" && return
    case "$1" in ipfs://*) return 0 ;; esac
    return 1
}

is_httpurl()
{
    case "$1" in http://*|https://*) return 0 ;; esac
    return 1
}

is_ftpurl()
{
    case "$1" in ftp://*) return 0 ;; esac
    return 1
}

is_rsyncurl()
{
    case "$1" in rsync://*) return 0 ;; esac
    return 1
}

# SSH/rsync URL: user@host:/path or host:/path (but not scheme://)
is_sshurl()
{
    # Exclude scheme:// and scheme:/ first, then match host:path
    case "$1" in *://*) return 1 ;; *:/*) return 1 ;; *:*) return 0 ;; esac
    return 1
}

cid_from_url()
{
    echo "$1" | sed -e 's|^ipfs://*||' -e 's|\?.*||'
}

is_numeric()
{
    case "$1" in *[!0-9]*|'') return 1 ;; esac
    return 0
}

is_protocol_relative_url()
{
    case "$1" in //*) return 0 ;; esac
    return 1
}

# Calculate average with outlier filtering (2σ rule)
# Input: space-separated values
# Output: average after removing outliers (values > 2σ from mean)
__calc_avg_filtered()
{
    local values="$1"
    local n=$(echo "$values" | wc -w)
    [ "$n" -lt 2 ] && { echo "$values" | awk '{print $1}'; return; }

    # Calculate mean and standard deviation, filter outliers, return average
    echo "$values" | awk '{
        n = NF
        if (n == 0) { print "0"; exit }
        sum = 0
        for (i = 1; i <= n; i++) sum += $i
        avg = sum / n

        # Calculate standard deviation
        sum2 = 0
        for (i = 1; i <= n; i++) sum2 += ($i - avg)^2
        std = sqrt(sum2 / n)

        # Filter: keep values within 2*std of mean
        fsum = 0; fn = 0
        for (i = 1; i <= n; i++) {
            diff = $i - avg
            if (diff < 0) diff = -diff
            if (diff <= 2 * std) { fsum += $i; fn++ }
        }

        if (fn > 0) printf "%.2f", fsum / fn
        else printf "%.2f", avg
    }'
}

# Get current time in nanoseconds (integer) for precise timing
# Falls back to seconds if %N is not supported (BusyBox)
__get_time_ns()
{
    local t
    t=$(date +%s%N 2>/dev/null)
    # If %N not supported, date outputs literal 'N' — fall back to seconds
    case "$t" in
        *N*) echo "$(date +%s)000000000" ;;
        *) echo "$t" ;;
    esac
}

# Single speedtest measurement with timeout (returns speed in MB/s)
# Downloads to temp file using eget, counts bytes with pv or wc -c
# Args: URL [timeout] [total_size]
__speedtest_single()
{
    local URL="$1"
    local timeout="${2:-3}"
    local total_size="$3"
    local tmpfile start_time end_time size
    local maxsize_opt=""

    [ "$MAXSIZE_VALUE" ] && maxsize_opt="--max-size $MAXSIZE_VALUE"

    tmpfile=$(mktemp)
    start_time=$(__get_time_ns)
    if [ -n "$verbose" ] && which pv >/dev/null 2>&1 ; then
        # pv shows progress to stderr (-s for total size if known)
        local pv_opts="-f"
        [ -n "$total_size" ] && pv_opts="$pv_opts -s $total_size"
        eget -q --read-timeout "$timeout" $maxsize_opt -O - "$URL" 2>/dev/null | pv $pv_opts > "$tmpfile" || true
    else
        eget -q --force --read-timeout "$timeout" $maxsize_opt -O "$tmpfile" "$URL" 2>/dev/null || true
    fi
    end_time=$(__get_time_ns)
    size=$(wc -c < "$tmpfile")
    rm -f "$tmpfile"

    # Calculate speed: size / time_ns in MB/s
    echo "$size $start_time $end_time" | awk '{
        time_ns = $3 - $2
        if (time_ns > 0) printf "%.2f", ($1 / (time_ns / 1000000000)) / 1024 / 1024
        else print "0"
    }'
}

# args: cmd <URL> <options>
# will run cmd <options> <URL>
# If CHECKMIRRORS is set and EGET_MIRRORS contains mirror hosts,
# will try each mirror on failure
download_with_mirroring()
{
    local CMD="$1"
    shift
    local URL="$1"
    shift

    local res
    $CMD "$@" "$URL" && return
    res=$?
    [ -n "$CHECKMIRRORS" ] || return $res

    # Default mirrors if EGET_MIRRORS is not set
    local mirrors="${EGET_MIRRORS:-https://mirror.eterfund.ru https://mirror.eterfund.org}"
    local MIRROR SECONDURL
    for MIRROR in $mirrors ; do
        # Replace protocol:// with mirror/, preserving original host as path component
        SECONDURL="$(echo "$URL" | sed -e "s|^[a-z]*://|$MIRROR/|")"
        $CMD "$@" "$SECONDURL" && return
    done
    return $res
}



check_tty

# Common option flags (used by all backends)
quiet=''
verbose=''
showprogress=''
nosslcheck=''
compressed=''
retryconnrefused=''
trustservernames=''
nodirectories=''

# Common option values
USERAGENT=''
HEADER_VALUE=''
TIMEOUT_VALUE=''
READTIMEOUT_VALUE=''
MAXSIZE_VALUE=''
TRIES_VALUE=''
COOKIES_FILE=''
USEOUTPUTDIR=''
FORCEIPV=''

# Download behavior
CONTINUE=''
FORCEOVERWRITE=''
TIMESTAMPING=''
NOGLOB=''

# Name/disposition options (passed as arguments, not built into __wget/__curl)
WGETNAMEOPTIONS='--content-disposition'
CURLFILENAMEOPTIONS='--remote-name --remote-time --remote-header-name'
CURLNAMEOPTIONS='--remote-time --remote-header-name'
AXELNAMEOPTIONS=''

# Query/action modes
LISTONLY=''
CHECKURL=''
CHECKSITE=''
GETRESPONSE=''
GETFILENAME=''
GETREALURL=''
GETIPFSCID=''
GETFILESIZE=''
LATEST=''
SECONDLATEST=''
CHECKMIRRORS=''
TARGETFILE=''
INPUTFILE=''

set_quiet()
{
    quiet=1
}

unset_quiet()
{
    quiet=''
}


eget_help()
{
cat <<EOF

eget - wget like downloader wrapper with wildcard (*) support in filename part of URL

Usage modes:
  eget [options] URL                      - download a single file by direct URL
  eget [options] URL URL2 URL3            - download multiple files
  eget [options] "http://site/dir/*.rpm"  - wildcard in URL: the URL is split into
                                  directory + mask, the directory listing page is fetched
                                  and files matching the mask are downloaded
  eget [options] http://site/page "*.rpm" - page search: eget fetches any page HTML,
                                  extracts all links (<a href=...>) and downloads those
                                  matching the mask (works on any page with links, not
                                  just directory listings, e.g. release pages)

Options:
    -q|--quiet                - quiet mode
    --verbose                 - verbose mode
    --show-progress           - display progress bar even in quiet mode
    -k|--no-check-certificate - skip SSL certificate chain support
    --no-content-disposition  - skip Content-Disposition header
    -H|--header               - use <header> (X-Cache:1 for example)
    -U|-A|--user-agent        - send browser like UserAgent
    --compressed              - request a compressed response and automatically decompress the content
    -4|--ipv4|--inet4-only    - use only IPV4
    -6|--ipv6|--inet6-only    - use only IPV6
    -O-|-O -                  - output downloaded file to stdout
    -O file                   - download to this file
    -P|--output-dir           - download to this directory

    -nd|--no-directories      - do not create a hierarchy of directories when retrieving recursively
    --no-glob                 - turn off file name globbing
    -c|--continue             - continue getting a partially-downloaded file
    --force|--allow-overwrite - force overwrite existing file
    -N|--timestamping         - only download if remote file is newer than local
    -i|--input-file FILE      - read URLs from FILE, one per line; each line can contain multiple mirror URLs (use - for stdin)
    -T|--timeout=N            - set the connection timeout to N seconds
    --read-timeout|--max-time=N - set the read/total timeout to N seconds
    --max-size=N              - limit download size to N bytes (Range header or curl --max-filesize)
    --retry-connrefused       - consider “connection refused” a transient error and try again
    -t|--tries                - set number of tries to number. Specify 0 or ‘inf’ for infinite retrying
    --load-cookies file       - load cookies from file before the first HTTP retrieval

EGET specific options:
    --latest                  - print only latest version of a file
    --second-latest           - print only second to latest version of a file
    --allow-mirrors           - try mirrors from EGET_MIRRORS if url is not accessible
    --trust-server-names      - use the name specified by the redirection
    --list|--list-only        - print only URLs

Commands:
    --check-url URL           - check if the URL exists (returns HTTP 200 OK)
    --check-site URL          - check if the site is accessible (returns HTTP 200 OK or 404 Not found)
    --get-response URL        - get response with all headers (ever if HEAD is not acceptable)
    --get-filename URL        - print filename for the URL (via Content-Disposition if applicable)
    --get-filesize URL        - print file size in bytes (via Content-Length)
    --get-real-url URL        - print URL after all redirects
    --get-ipfs-cid URL        - print CID for URL (after all redirects)
    --speedtest URL           - measure download speed for the URL
    --tsv                     - output --speedtest results in TSV format
    --measurements N       - number of measurements for --speedtest (default: 3)

Supported URLs:
  ftp:// http:// https:// file:/ ipfs:// rsync:// [user@]host:/path

Supported backends (set like EGET_BACKEND=curl)
  wget, curl and partially aria2c, axel, rsync

Environment variables:
  EGET_BACKEND              - force specific backend (wget, wget2, curl, aria2c, axel)
  EGET_OPTIONS              - extra options applied after command line args
  EGET_MIRRORS              - override default mirrors for --allow-mirrors
  EGET_WGET_OPTIONS         - extra options passed to wget
  EGET_CURL_OPTIONS         - extra options passed to curl
  EGET_ARIA2_OPTIONS        - extra options passed to aria2c
  EGET_AXEL_OPTIONS         - extra options passed to axel

Examples:
  $ eget http://ftp.somesite.ru/package-*.x64.tar
  $ eget http://ftp.somesite.ru/package *.tar
  $ eget https://github.com/owner/project package*.ext
  $ eget https://disk.yandex.ru/d/HASH
  $ eget -O myname ipfs://QmVRUjnsnxHWkjq91KreCpUk4D9oZEbMwNQ3rzdjwND5dR
  $ eget --list http://ftp.somesite.ru/package-*.tar
  $ eget --check-url http://ftp.somesite.ru/test
  $ eget --list http://download.somesite.ru 'package-*.tar.xz'
  $ eget --list --latest https://github.com/telegramdesktop/tdesktop/releases 'tsetup.*.tar.xz'

EOF
}


if [ -z "$1" ] ; then
    echo "eget - wget like downloader wrapper with wildcard (*) support, uses wget or curl as backend" >&2
    echo "Run $0 --help to get help" >&2
    exit 1
fi

__eget_parse_options()
{
local argument
local argvalue
local count="$#"
while [ -n "$1" ] ; do
    argument="${1%%=*}"
    if [ "$argument" = "$1" ] ; then
        argvalue=""
    else
        argvalue="${1#*=}"
    fi
    case "$argument" in
        -h|--help)
            eget_help
            return
            ;;
        -q|--quiet)
            set_quiet
            ;;
        --verbose)
            verbose="$1"
            ;;
        --show-progress)
            showprogress=1
            ;;
        -k|--no-check-certificate)
            nosslcheck=1
            ;;
        --no-content-disposition)
            WGETNAMEOPTIONS=''
            CURLFILENAMEOPTIONS=''
            CURLNAMEOPTIONS=''
            AXELNAMEOPTIONS=''
            ;;
        -H|--header)
            # TODO: error if header value contains spaces
            if [ -z "$argvalue" ];then
                shift
                argvalue="$(printf '%s' "$1" | tr -d ' ')"
            fi
            [ -z "$argvalue" ] && fatal "Error: --header requires an argument"
            HEADER_VALUE="$argvalue"
            ;;
        -P|--output-dir)
            if [ -z "$argvalue" ];then
                shift
                argvalue="$1"
            fi
            [ -z "$argvalue" ] && fatal "Error: --output-dir requires an argument"
            USEOUTPUTDIR="$argvalue"
            ;;
        -U|-A|--user-agent)
            USERAGENT="Mozilla/5.0 (X11; Linux $(uname -m)) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/132.0.0.0 Safari/537.36"
            ;;
        --compressed)
            compressed=1
            ;;
        -4|--ipv4|--inet4-only)
            FORCEIPV="-4"
            ;;
        -6|--ipv6|--inet6-only)
            FORCEIPV="-6"
            ;;
        --list|--list-only)
            LISTONLY="$1"
            set_quiet
            ;;
        --check-url)
            CHECKURL="$1"
            #set_quiet
            ;;
        --check-site|--check)
            CHECKSITE="$1"
            #set_quiet
            ;;
        --get-filename)
            GETFILENAME="$1"
            ;;
        --get-response)
            GETRESPONSE="$1"
            ;;
        --get-real-url)
            GETREALURL="$1"
            ;;
        --get-ipfs-cid)
            GETIPFSCID="$1"
            ;;
        --get-filesize)
            GETFILESIZE="$1"
            ;;
        --speedtest)
            SPEEDTEST="$1"
            ;;
        --measurements)
            if [ -z "$argvalue" ];then
                shift
                argvalue="$1"
            fi
            [ -z "$argvalue" ] && fatal "Error: --measurements requires an argument"
            ! is_numeric "$argvalue" && fatal "Error: --measurements requires a numeric value, got '$argvalue'"
            SPEEDTEST_COUNT="$argvalue"
            ;;
        --tsv)
            TSV="$1"
            ;;
        --latest)
            LATEST="$1"
            ;;
        --second-latest)
            SECONDLATEST="$1"
            ;;
        --allow-mirrors|--check-mirrors)
            CHECKMIRRORS="$1"
            ;;
        -O)
            shift
            TARGETFILE="$1"
            ;;
        -O-)
            TARGETFILE="-"
            ;;
        -nd|--no-directories)
            nodirectories=1
            ;;
        --no-glob)
            NOGLOB="--no-glob"
            ;;
        -c|--continue)
            CONTINUE=1
            # curl: --continue-at and --remote-header-name cannot be combined
            CURLFILENAMEOPTIONS='--remote-name --remote-time'
            CURLNAMEOPTIONS='--remote-time'
            ;;
        --force|--allow-overwrite)
            FORCEOVERWRITE=1
            ;;
        -N|--timestamping)
            TIMESTAMPING="1"
            ;;
        -i|--input-file)
            if [ -z "$argvalue" ];then
                shift
                argvalue="$1"
            fi
            [ -z "$argvalue" ] && fatal "Error: --input-file requires an argument"
            INPUTFILE="$argvalue"
            ;;
        -T|--timeout)
            if [ -z "$argvalue" ];then
                shift
                argvalue="$1"
            fi
            [ -z "$argvalue" ] && fatal "Error: --timeout requires an argument"
            ! is_numeric "$argvalue" && fatal "Error: --timeout requires a numeric value, got '$argvalue'"
            TIMEOUT_VALUE="$argvalue"
            ;;
        --read-timeout|--max-time)
            if [ -z "$argvalue" ];then
                shift
                argvalue="$1"
            fi
            [ -z "$argvalue" ] && fatal "Error: --read-timeout requires an argument"
            ! is_numeric "$argvalue" && fatal "Error: --read-timeout requires a numeric value, got '$argvalue'"
            READTIMEOUT_VALUE="$argvalue"
            ;;
        --max-size)
            if [ -z "$argvalue" ];then
                shift
                argvalue="$1"
            fi
            [ -z "$argvalue" ] && fatal "Error: --max-size requires an argument"
            ! is_numeric "$argvalue" && fatal "Error: --max-size requires a numeric value (bytes), got '$argvalue'"
            MAXSIZE_VALUE="$argvalue"
            ;;
        --retry-connrefused)
            retryconnrefused=1
            ;;
        --trust-server-names)
            trustservernames=1
            ;;
        -t|--tries)
            if [ -z "$argvalue" ];then
                shift
                argvalue="$1"
            fi
            [ -z "$argvalue" ] && fatal "Error: --tries requires an argument"

            case "$argvalue" in
                0|inf)
                    TRIES_VALUE="$argvalue"
                    ;;

                *)
                    if ! is_numeric "$argvalue" ; then
                        fatal "Invalid value for --tries: '$argvalue' (must be a number, 0, or 'inf')"
                    fi
                    TRIES_VALUE="$argvalue"
                    ;;
            esac
            ;;
        --load-cookies)
            if [ -z "$argvalue" ];then
                shift
                argvalue="$1"
            fi
            [ -z "$argvalue" ] && fatal "Error: --load-cookies requires an argument"
            COOKIES_FILE="$argvalue"
            ;;
        -*)
            fatal "Unknown option '$1', check eget --help."
            ;;
        *)
            return $(($count-$#))
            ;;
    esac
    shift
done
return $(($count-$#))
}

__eget_parse_options "$@"
# no more than 255 options
shift $?
__eget_parse_options $EGET_OPTIONS

#############################3
# defaults

# https://github.com/ipfs/kubo/issues/5541
ipfs_diag_timeout='--timeout 20s'

ipfs_api_local="/ip4/127.0.0.1/tcp/5001"
[ -n "$EGET_IPFS_API" ] && ipfs_api_local="$EGET_IPFS_API"

ipfs_api_brave="/ip4/127.0.0.1/tcp/45005"

# Public IPFS http gateways
ipfs_gateways="https://dhash.ru/ipfs https://ipfs.io/ipfs https://gateway.pinata.cloud/ipfs https://dweb.link/ipfs"

# Test data: https://etersoft.ru/templates/etersoft/images/logo.png
ipfs_checkQm="QmYwf2GAMvHxfFiUFL2Mr6KUG6QrDiupqGc8ms785ktaYw"

get_ipfs_brave()
{
    local ipfs_brave="$(ls ~/.config/BraveSoftware/Brave-Browser/*/*/go-ipfs_* 2>/dev/null | sort | tail -n1)"
    [ -n "$ipfs_brave" ] && [ -x "$ipfs_brave" ] || return
    echo "$ipfs_brave"
}

ipfs_api_access()
{
    [ -n "$IPFS_CMD" ] || fatal "IPFS is disabled"
    if [ -n "$verbose" ] ; then
         verdocmd $IPFS_CMD --api $IPFS_API $ipfs_diag_timeout diag sys >/dev/null
    else
         verdocmd $IPFS_CMD --api $IPFS_API $ipfs_diag_timeout diag sys >/dev/null 2>/dev/null
    fi
}

ipfs_check()
{
    [ -n "$IPFS_CMD" ] || fatal "IPFS is disabled"
    verdocmd $IPFS_CMD --api $IPFS_API $ipfs_diag_timeout cat "$1" >/dev/null
}

check_ipfs_gateway()
{
    local ipfs_gateway="$1"
    # TODO: check checksum
    if docmd eget --check-url "$ipfs_gateway/$ipfs_checkQm" ; then
        ipfs_mode="gateway"
        return
    fi

    if docmd eget --check-site "$(dirname "$ipfs_gateway")" ; then
       info "IPFS gateway $ipfs_gateway is accessible, but can't return shared $ipfs_checkQm"
    else
       info "IPFS gateway $(dirname "$ipfs_gateway") is not accessible"
    fi

    return 1
}

select_ipfs_gateway()
{

    IPFS_GATEWAY=''

    # if set some http gateway, use only it
    if [ -n "$EGET_IPFS_GATEWAY" ] ; then
        check_ipfs_gateway "$EGET_IPFS_GATEWAY" && IPFS_GATEWAY="$EGET_IPFS_GATEWAY" || ipfs_mode="disabled"
        return
    fi

    # check public http gateways
    for ipfs_gateway in $ipfs_gateways ; do
        check_ipfs_gateway $ipfs_gateway || continue
        IPFS_GATEWAY="$ipfs_gateway"
        return
    done

    ipfs_mode="disabled"
    return 1
}


select_ipfs_mode()
{
    IPFS_CMD="$(print_command_path ipfs)"
    if [ -n "$IPFS_CMD" ] ; then
        IPFS_API="$ipfs_api_local"
        if ipfs_api_access ; then
            ipfs_mode="local" && return
            #if ipfs_check "$ipfs_checkQm" ; then
            #    ipfs_mode="local" && return
            #else
            #    info "Skipped local: it is accessible via $IPFS_CMD --api $IPFS_API, but can't return shared $ipfs_checkQm"
            #fi
        fi
    fi

    # disabled, browser not for mass downloading
    IPFS_CMD="$(get_ipfs_brave)"
    # if no EGET_IPFS_API, check brave
    if false && [ -z "$EGET_IPFS_API" ] && [ -n "$IPFS_CMD" ] ; then
        IPFS_API="$ipfs_api_brave"
        if ipfs_api_access ; then
            ipfs_mode="brave" && return
            #if ipfs_check "$ipfs_checkQm" ; then
            #    ipfs_mode="brave" && return
            #else
            #    info "Skipped Brave: it is accessible via $IPFS_CMD --api $IPFS_API, but can't return shared $ipfs_checkQm"
            #fi
        fi
    fi

    select_ipfs_gateway
}


# Functions for work with eget ipfs db

# tac all IPFS DB files (last file first, so most recent entries come first)
__eget_ipfs_db_tac()
{
	local f files=""
	local IFS=': '
	for f in $EGET_IPFS_DB ; do
		[ -r "$f" ] && files="$f $files"
	done
	IFS=' '
	for f in $files ; do
		tac "$f"
	done
}

# get last IPFS DB file (for writing)
__eget_ipfs_db_last()
{
	local f last
	local IFS=': '
	for f in $EGET_IPFS_DB ; do
		[ -n "$f" ] && last="$f"
	done
	echo "$last"
}

get_cid_by_url()
{
    local URL="$1"
    [ -n "$EGET_IPFS_DB" ] || return
    is_fileurl "$URL" && return 1
    __eget_ipfs_db_tac | grep -F "$URL Qm" | cut -f2 -d" " | grep -E "Qm[[:alnum:]]{44}" | head -n1
}

put_cid_and_url()
{
    local URL="$1"
    local CID="$2"
    local FN="$3"
    local DBFILE
    DBFILE="$(__eget_ipfs_db_last)"
    [ -w "$DBFILE" ] || return

    is_fileurl "$URL" && return

    local ac="$(get_url_by_cid "$CID")"
    if [ "$ac" = "$URL" ] ; then
        info "CID $CID is already exist as the same URL $URL in IPFS DB, skipping"
        return
    fi
    echo "$URL $CID $FN" >> "$DBFILE"
    info "Placed in $DBFILE: $URL $CID $FN"
}

get_filename_by_cid()
{
    local CID="$1"
    [ -z "$EGET_IPFS_DB" ] && basename "$CID" && return
    __eget_ipfs_db_tac | grep -F " $CID " | head -n1 | cut -f3 -d" "
}

get_url_by_cid()
{
    local CID="$1"
    [ -z "$CID" ] && fatal "get_url_by_cid: CID is empty"
    [ -z "$EGET_IPFS_DB" ] && echo "$CID" && return
    __eget_ipfs_db_tac | grep -F " $CID " | head -n1 | cut -f1 -d" "
}

###################

# Save original backend before IPFS autodetection may call eget() recursively
ORIG_EGET_BACKEND="$EGET_BACKEND"

ipfs_mode="$EGET_IPFS"

# enable auto mode when set $EGET_IPFS_DB
[ -z "$ipfs_mode" ] && [ -n "$EGET_IPFS_DB" ] && ipfs_mode="auto"

if [ -n "$LISTONLY$CHECKURL$CHECKSITE" ] ; then
    ipfs_mode=""
    EGET_IPFS_DB=''
fi


if [ -n "$ipfs_mode" ] && [ -n "$EGET_IPFS_DB" ] ; then
    DBFILE="$(__eget_ipfs_db_last)"
    ddb="$(dirname "$DBFILE")"
    if [ -d "$ddb" ] ; then
        info "Using eget IPFS db $EGET_IPFS_DB"
        [ -r "$DBFILE" ] || touch "$DBFILE"
    else
        EGET_IPFS_DB=''
    fi
fi


# detect if we run with ipfs:// or with auto
if is_ipfsurl "$1" && [ -z "$ipfs_mode" ] || [ "$ipfs_mode" = "auto" ] ; then
    info "Autodetecting available IPFS relay..."
    select_ipfs_mode
    info "Auto selected IPFS mode: $ipfs_mode"
    [ "$ipfs_mode" = "gateway" ] && info "Since the local ipfs service is not accessible, the http gateway will be used."
else
    [ "$ipfs_mode" = "gateway" ] && select_ipfs_gateway
    [ -n "$ipfs_mode" ] && info "IPFS mode: $ipfs_mode"
fi

IPFS_CMD=''

if [ "$ipfs_mode" = "disabled" ] ; then

ipfs_get()
{
    fatal "IPFS is disabled"
}

ipfs_put()
{
    fatal "IPFS is disabled"
}

ipfs_cat()
{
    fatal "IPFS is disabled"
}


elif [ "$ipfs_mode" = "brave" ] ; then
    IPFS_CMD="$(get_ipfs_brave)" || fatal "Can't find ipfs command in Brave"
    IPFS_PRETTY_CMD="~Brave-Browser/$(basename "$IPFS_CMD")"
    IPFS_API="$ipfs_api_brave"
    ipfs_api_access || fatal "Can't access to Brave IPFS API (Brave browser is not running and IPFS is not activated?)"
    info "Will use $IPFS_PRETTY_CMD --api $IPFS_API"

elif [ "$ipfs_mode" = "local" ] ; then
    IPFS_CMD="$(print_command_path ipfs)" || fatal "Can't find ipfs command"
    IPFS_PRETTY_CMD="$IPFS_CMD"
    IPFS_API="$ipfs_api_local"
    ipfs_api_access || fatal "Can't access to IPFS API (ipfs daemon is not running?)"
    info "Will use $IPFS_PRETTY_CMD --api $IPFS_API"

elif [ "$ipfs_mode" = "gateway" ] ; then
    info "Will use eget $IPFS_GATEWAY/HASH"

ipfs_get_real_url()
{
    [ -n "$IPFS_GATEWAY" ] || fatal "ipfs http gateway is not set"
    echo "$IPFS_GATEWAY/$1"
}

ipfs_get()
{
    if [ -n "$2" ] ; then
        docmd eget -O "$2" "$(ipfs_get_real_url "$1")"
    else
        docmd eget "$(ipfs_get_real_url "$1")"
    fi
}

ipfs_cat()
{
    # FIXME:
    ipfs_get "$1" "-"
}

ipfs_put()
{
    info "IPFS put skipped when a gateway is used"
    return 1
}
elif [ -z "$ipfs_mode" ] ; then
    :
else
    fatal "Unsupported eget ipfs mode $ipfs_mode"
fi

if [ -n "$IPFS_CMD" ] ; then

ipfs_get_real_url()
{
    return 1
}

ipfs_get()
{
    [ -n "$IPFS_CMD" ] || fatal "ipfs api is not usable"
    if [ -n "$2" ] ; then
        showcmd $IPFS_PRETTY_CMD --api $IPFS_API get -o "$2" "$1"
        $IPFS_CMD --api $IPFS_API get -o "$2" "$1"
    else
        showcmd $IPFS_PRETTY_CMD --api $IPFS_API get "$1"
        $IPFS_CMD --api $IPFS_API get "$1"
    fi
}

ipfs_put()
{
    [ -n "$IPFS_CMD" ] || fatal "ipfs api is not usable"

    # detect if -q is used (will output Qm instead of addded Qm)
    local qu="$1"
    [ "$qu" = "-q" ] || qu=''

    showcmd $IPFS_PRETTY_CMD --api $IPFS_API add "$@"

    local res
    res="$($IPFS_CMD --api $IPFS_API add "$@")" || return

    if [ -z "$qu" ] ; then
        res="$(echo "$res" | grep "^added Qm")" || return
        res="$(echo "$res" | cut -f2 -d" ")"
    fi

    is_ipfs_hash "$res" && echo "$res" && return
    fatal "Can't recognize $res IPFS hash"
}

ipfs_cat()
{
    [ -n "$IPFS_CMD" ] || fatal "ipfs api is not usable"
    showcmd $IPFS_PRETTY_CMD --api $IPFS_API cat "$1"
    $IPFS_CMD --api $IPFS_API cat "$1"
}

fi
###############################



# override backend by URL type
if is_fileurl "$1" ; then
    EGET_BACKEND="file"
elif is_ipfsurl "$1" ; then
    EGET_BACKEND="ipfs"
elif is_rsyncurl "$1" || is_sshurl "$1" ; then
    EGET_BACKEND="rsync"
fi

orig_EGET_BACKEND="$EGET_BACKEND"
EGET_BACKEND="${EGET_BACKEND##*/}"

# lazy backend detection: only check what we actually need
case "$orig_EGET_BACKEND" in
    file|ipfs)
        ;;
    rsync)
        RSYNC="$(print_command_path rsync)"
        [ -n "$RSYNC" ] || fatal "There are no rsync in the system. Install it with $ epm install rsync"
        ;;
    */wget|*/wget2)
        WGET="$orig_EGET_BACKEND"
        [ -x "$WGET" ] || fatal "There are no $orig_EGET_BACKEND in the system but you forced using it via EGET_BACKEND. Install it with $ epm install wget"
        EGET_BACKEND="wget"
        ;;
    wget2)
        WGET="$(print_command_path wget2)"
        [ -n "$WGET" ] || fatal "There are no wget2 in the system but you forced using it via EGET_BACKEND. Install it with $ epm install wget2"
        EGET_BACKEND="wget"
        ;;
    wget)
        WGET="$(print_command_path wget)"
        [ -n "$WGET" ] || fatal "There are no wget in the system but you forced using it via EGET_BACKEND. Install it with $ epm install wget"
        ;;
    */curl)
        CURL="$orig_EGET_BACKEND"
        [ -x "$CURL" ] || fatal "There are no $orig_EGET_BACKEND in the system but you forced using it via EGET_BACKEND. Install it with $ epm install curl"
        ;;
    curl)
        CURL="$(print_command_path curl)"
        [ -n "$CURL" ] || fatal "There are no curl in the system but you forced using it via EGET_BACKEND. Install it with $ epm install curl"
        ;;
    */aria2|*/aria2c)
        ARIA2="$orig_EGET_BACKEND"
        [ -x "$ARIA2" ] || fatal "There are no $orig_EGET_BACKEND in the system but you forced using it via EGET_BACKEND. Install it with $ epm install aria2"
        EGET_BACKEND="aria2"
        # aria2 needs wget for headers and stdout
        WGET="$(print_command_path wget)"
        ;;
    aria2|aria2c)
        ARIA2="$(print_command_path aria2c || print_command_path aria2)"
        [ -n "$ARIA2" ] || fatal "There are no aria2c in the system but you forced using it via EGET_BACKEND. Install it with $ epm install aria2"
        EGET_BACKEND="aria2"
        # aria2 needs wget for headers and stdout
        WGET="$(print_command_path wget)"
        ;;
    */axel)
        AXEL="$orig_EGET_BACKEND"
        [ -x "$AXEL" ] || fatal "There are no $orig_EGET_BACKEND in the system but you forced using it via EGET_BACKEND. Install it with $ epm install axel"
        # axel needs wget for headers and stdout
        WGET="$(print_command_path wget)"
        ;;
    axel)
        AXEL="$(print_command_path axel)"
        [ -n "$AXEL" ] || fatal "There are no axel in the system but you forced using it via EGET_BACKEND. Install it with $ epm install axel"
        # axel needs wget for headers and stdout
        WGET="$(print_command_path wget)"
        ;;
    '')
        # default: try wget first, then curl
        WGET="$(print_command_path wget)"
        if [ -n "$WGET" ] ; then
            EGET_BACKEND="wget"
        else
            CURL="$(print_command_path curl)"
            if [ -n "$CURL" ] ; then
                EGET_BACKEND="curl"
            else
                fatal "There are no wget nor curl in the system. Install something with $ epm install wget"
            fi
        fi
        ;;
    *)
        fatal "Unknown EGET_BACKEND $EGET_BACKEND"
        ;;
esac

# Detect wget2 (incompatible --spider -S output format for header operations)
# Detect busybox wget (no --version support, lacks --tries and most long options)
if [ -n "$WGET" ] ; then
    if $WGET --version 2>&1 | head -1 | grep -q "^GNU Wget2" ; then
        WGET2=1
    elif ! $WGET --version >/dev/null 2>&1 ; then
        BUSYBOX_WGET=1
    fi
fi

# Wrapper for wget command with all configured options
# Defined globally so it can be used by aria2/axel backends for header operations
__wget()
{
    local outputdir="$USEOUTPUTDIR"
    if [ -n "$WGET2" ] ; then
        local arg
        for arg in "$@" ; do
            case "$arg" in
                ftp://*|ftps://*)
                    fatal "wget2 does not support FTP, use EGET_BACKEND=wget or EGET_BACKEND=curl" ;;
            esac
        done
        # wget2 treats absolute -P path as relative to the current dir, so make it relative via ../
        case "$outputdir" in
            /*) outputdir="$(echo "$PWD" | sed -e 's|/[^/]*|../|g')${outputdir#/}" ;;
        esac
    fi
    [ "$outputdir" ] && set -- -P "$outputdir" "$@"
    [ "$USERAGENT" ] && set -- -U "$USERAGENT" "$@"
    [ "$trustservernames" ] && set -- --trust-server-names "$@"
    [ "$COOKIES_FILE" ] && set -- --load-cookies "$COOKIES_FILE" "$@"
    # Default: --tries 1 (single attempt), can be overridden
    # busybox wget doesn't support --tries
    [ -z "$BUSYBOX_WGET" ] && set -- --tries "${TRIES_VALUE:-1}" "$@"
    [ "$retryconnrefused" ] && set -- --retry-connrefused "$@"
    [ "$TIMEOUT_VALUE" ] && set -- --timeout "$TIMEOUT_VALUE" "$@"
    [ "$nodirectories" ] && set -- -nd "$@"
    [ "$nosslcheck" ] && set -- --no-check-certificate "$@"
    [ "$HEADER_VALUE" ] && set -- --header="$HEADER_VALUE" "$@"
    # wget2 requests and decodes compressed content by default and has no --compression=auto
    [ "$compressed" ] && [ -z "$WGET2" ] && set -- --compression=auto "$@"
    [ "$NOGLOB" ] && set -- --no-glob "$@"
    [ "$showprogress" ] && set -- --show-progress "$@"
    [ "$quiet" ] && set -- -q "$@"
    [ "$FORCEIPV" ] && set -- "$FORCEIPV" "$@"
    if [ "$READTIMEOUT_VALUE" ] ; then
        docmd timeout "${READTIMEOUT_VALUE}s" $WGET $EGET_WGET_OPTIONS "$@"
    else
        docmd $WGET $EGET_WGET_OPTIONS "$@"
    fi
}

# wget wrapper for downloads (adds -c/-N flags)
__wget_download()
{
    [ -n "$CONTINUE" ] && set -- -c "$@"
    [ -n "$TIMESTAMPING" ] && set -- -N "$@"
    [ "$MAXSIZE_VALUE" ] && set -- --header="Range: bytes=0-$(($MAXSIZE_VALUE - 1))" "$@"
    __wget "$@"
}

# Helper function for timestamping with aria2/axel (needs to be outside backend blocks)
__timestamping_download()
{
    local URL="$1"
    local TARGETFILE="$2"
    local DOWNLOAD_CMD="$3"  # will be "__aria2 ..." or "__axel ..."

    # If file doesn't exist or is empty, just download
    if [ ! -s "$TARGETFILE" ] ; then
        eval "$DOWNLOAD_CMD"
        return
    fi

    # Get Last-Modified header
    local remote_modified="$(url_get_header "$URL" "Last-Modified")"

    if [ -z "$remote_modified" ] ; then
        info "Warning: Server did not provide Last-Modified header, downloading anyway"
        eval "$DOWNLOAD_CMD"
        return
    fi

    # Convert HTTP date to unix timestamp
    local remote_timestamp="$(date -d "$remote_modified" '+%s' 2>/dev/null)"
    if [ -z "$remote_timestamp" ] ; then
        info "Warning: Could not parse Last-Modified date '$remote_modified', downloading anyway"
        eval "$DOWNLOAD_CMD"
        return
    fi

    # Get local file timestamp
    local local_timestamp="$(stat -c '%Y' "$TARGETFILE" 2>/dev/null)"
    [ -z "$local_timestamp" ] && local_timestamp=0

    # Compare timestamps
    if [ "$remote_timestamp" -gt "$local_timestamp" ] ; then
        info "Remote file is newer, downloading..."
        eval "$DOWNLOAD_CMD" || return 1
        # Set timestamp from server
        touch -d "$remote_modified" "$TARGETFILE" 2>/dev/null
    else
        info "Local file is up to date, skipping download"
    fi
}

# Transform wget2 -S output to standard HTTP header format
# wget2 uses ":status: NNN" instead of "HTTP/1.1 NNN Status"
# and lowercase header names without leading spaces
__wget2_filter_response()
{
	# --save-headers keeps CRLF line endings; wget2 2.x prints "Enqueuing URL" for redirects
	tr -d '\r' | \
	sed -n -e 's/^:status: \([0-9]*\)/HTTP\/2 \1/p' -e '/^HTTP\//p' -e '/^[A-Za-z][A-Za-z-]*: /p' -e 's|^Enqueu[a-z]* \(https\?://.*\)|location: \1|p' | \
	sed -e 's/^\([A-Za-z-]*:\)/\L\1/'
}

# Extract HTTP headers from wget1 -S output and normalize:
# strip leading spaces, convert header names to lowercase
__wget1_filter_response()
{
	sed -n -e 's/^ *\(HTTP\/[12.]*\)/\1/p' -e 's/^  \([A-Za-z].*: \)/\1/p' | \
	sed -e 's/^\([A-Za-z-]*:\)/\L\1/'
}

# get HTTP response headers (wget-based, used by wget/aria2/axel backends)
__wget_url_get_response()
{
	local URL="$1"
	local answer

	if [ -n "$WGET2" ] ; then
		# wget2 -S is broken for HTTP/1.1 (shows only a few headers),
		# use --save-headers to stdout and filter header lines.
		# wget2 -q suppresses -S output (unlike wget1), so don't use quiet=1
		answer="$(__wget --timeout 20 --tries 1 --method=HEAD --save-headers -O - "$URL" 2>&1 | tr -d '\0' | __wget2_filter_response)"
		if echo "$answer" | grep -q "^HTTP/[12.]* 40[45]" ; then
			__wget --timeout 20 --tries 1 --save-headers --header="Range: bytes=0-0" -O - "$URL" 2>&1 | tr -d '\0' | __wget2_filter_response
			return
		fi
		echo "$answer"
		return
	fi

	answer="$(quiet=1 __wget --timeout 20 --tries 1 --spider -S "$URL" 2>&1 | __wget1_filter_response)"
	# HTTP/1.1 405 Method Not Allowed
	# HTTP/1.1 404 Not Found
	if echo "$answer" | grep -q "^HTTP/[12.]* 40[45]" ; then
		quiet=1 __wget --timeout 20 --tries 1 -O/dev/null --header="Range: bytes=0-0" -S "$URL" 2>&1 | __wget1_filter_response
		return
	fi
	echo "$answer"
}

if [ "$EGET_BACKEND" = "file" ] ; then

# put remote content to stdout
url_scat()
{
    local URL="$1"
    cat "$(path_from_url "$URL")"
}

# download to default name of to $2
url_sget()
{
    local URL="$1"
    if [ "$2" = "/dev/stdout" ] || [ "$2" = "-" ] ; then
       scat "$URL"
       return
    elif [ -n "$2" ] ; then
       cp -av "$(path_from_url "$URL")" "$2"
       return
    fi
    cp -av "$(path_from_url "$URL")" .
}

url_pget()
{
    #[ -n "$USEOUTPUTDIR" ] || fatal "USEOUTPUTDIR is not set"
    local URL
    for URL in "$@" ; do
        cp -av "$(path_from_url "$URL")" "$USEOUTPUTDIR"
    done
}

url_check_accessible()
{
    local URL="$1"
    test -e "$(path_from_url "$URL")"
}

url_check_available()
{
    local URL="$1"
    test -e "$(path_from_url "$URL")"
}

url_get_filename()
{
    basename "$1"
}

url_get_real_url()
{
    echo "$1"
}

elif [ "$EGET_BACKEND" = "ipfs" ] ; then

# put remote content to stdout
url_scat()
{
    local URL="$1"
    ipfs_cat "$(cid_from_url "$URL")"
}

# download to default name of to $2
url_sget()
{
    local URL="$1"
    if [ "$2" = "/dev/stdout" ] || [ "$2" = "-" ] ; then
       scat "$URL"
       return
    elif [ -n "$2" ] ; then
       ipfs_get "$(cid_from_url "$URL")" "$2"
       return
    fi

    local fn="$(url_print_filename_from_url "$URL")"
    if [ -n "$fn" ] ; then
       ipfs_get "$(cid_from_url "$URL")" "$fn"
       return
    fi

    ipfs_get "$(cid_from_url "$URL")"
}

url_pget()
{
    #[ -n "$USEOUTPUTDIR" ] || fatal "USEOUTPUTDIR is not set"
    local URL
    for URL in "$@" ; do
        local fn="$(url_print_filename_from_url "$URL")"
        if [ -z "$fn" ] ; then
           fn="$(basename "$URL")"
        fi
        ipfs_get "$(cid_from_url "$URL")" "$USEOUTPUTDIR/$fn"
    done
}

url_check_accessible()
{
    local URL="$1"
    # TODO: improve me
    scat "$URL" >/dev/null
}

url_check_available()
{
    local URL="$1"
    # TODO: improve me
    scat "$URL" >/dev/null
}

url_print_filename_from_url()
{
    local URL="$1"
    local fn="$(echo "$URL" | sed -e 's|ipfs://.*\?filename=||')"
    [ "$URL" != "$fn" ] && echo "$fn" && return
}

url_get_filename()
{
    local URL="$1"
    url_print_filename_from_url "$URL" && return
    local CID="$(cid_from_url "$URL")"
    get_filename_by_cid "$CID"
}

url_get_real_url()
{
    local URL="$1"
    local CID="$(cid_from_url "$URL")"
    # if we use gateway, return URL with gateway
    ipfs_get_real_url "$URL" && return
    get_url_by_cid "$CID"
}


elif [ "$EGET_BACKEND" = "wget" ] ; then

# put remote content to stdout
url_scat()
{
    local URL="$1"
    download_with_mirroring __wget "$URL" -O- && return
    local RES=$?
    [ -n "$quiet" ] || return $RES
    unset_quiet
    download_with_mirroring __wget "$URL" -O-
}

# download to default name of to $2
url_sget()
{
    local URL="$1"
    if [ "$2" = "/dev/stdout" ] || [ "$2" = "-" ] ; then
       scat "$URL"
       return
    elif [ -n "$2" ] ; then
       if [ -n "$TIMESTAMPING" ] ; then
           # wget's -N is incompatible with -O, use manual timestamping
           __timestamping_download "$URL" "$2" "TIMESTAMPING='' download_with_mirroring __wget_download \"$URL\" -O \"$2\""
       else
           download_with_mirroring __wget_download "$URL" -O "$2"
       fi
       return
    fi
# TODO: поддержка rsync для известных хостов?
# Не качать, если одинаковый размер и дата
# -nc
# TODO: overwrite always
    download_with_mirroring __wget_download "$URL" $WGETNAMEOPTIONS
}

url_pget()
{
    #[ -n "$USEOUTPUTDIR" ] || fatal "USEOUTPUTDIR is not set"
    download_with_mirroring __wget_download $WGETNAMEOPTIONS "$@"
}

# Download file with mirror fallback (try each URL until success)
sget_with_mirrors()
{
    local URL
    for URL in "$@" ; do
        __wget_download $WGETNAMEOPTIONS "$URL" && return 0
    done
    return 1
}

url_get_response()
{
	__wget_url_get_response "$@"
}

elif [ "$EGET_BACKEND" = "curl" ] ; then

__curl()
{
    [ "$USEOUTPUTDIR" ] && set -- --create-dirs --output-dir "$USEOUTPUTDIR" "$@"
    [ "$USERAGENT" ] && set -- -A "$USERAGENT" "$@"
    [ "$trustservernames" ] && set -- -w '%{url_effective}' "$@"
    [ "$COOKIES_FILE" ] && set -- --cookie "$COOKIES_FILE" "$@"
    # curl --retry is number of retries (not tries), so subtract 1
    if [ "$TRIES_VALUE" ] ; then
        case "$TRIES_VALUE" in
            0|inf) set -- --retry 1000 "$@" ;;
            *)     set -- --retry $(($TRIES_VALUE - 1)) "$@" ;;
        esac
    fi
    [ "$retryconnrefused" ] && set -- --retry-connrefused "$@"
    [ "$READTIMEOUT_VALUE" ] && set -- --max-time "$READTIMEOUT_VALUE" "$@"
    [ "$TIMEOUT_VALUE" ] && set -- --connect-timeout "$TIMEOUT_VALUE" "$@"
    [ "$nosslcheck" ] && set -- -k "$@"
    [ "$HEADER_VALUE" ] && set -- --header "$HEADER_VALUE" "$@"
    [ "$compressed" ] && set -- --compressed "$@"
    [ "$showprogress" ] && set -- --progress-bar "$@"
    [ "$quiet" ] && set -- -s "$@"
    [ "$FORCEIPV" ] && set -- "$FORCEIPV" "$@"
    set -- --fail -L "$@"
    docmd $CURL $EGET_CURL_OPTIONS "$@"
}

# curl wrapper for downloads (adds -C - for continue)
__curl_download()
{
    [ -n "$CONTINUE" ] && set -- -C - "$@"
    [ "$MAXSIZE_VALUE" ] && set -- --header "Range: bytes=0-$(($MAXSIZE_VALUE - 1))" "$@"
    __curl "$@"
}
# put remote content to stdout
url_scat()
{
    local URL="$1"
    download_with_mirroring __curl "$URL" --output - && return
    local RES=$?
    [ -n "$quiet" ] || return $RES
    unset_quiet
    download_with_mirroring __curl "$URL" --output -
}

# Helper to check Last-Modified for curl timestamping
__curl_check_timestamp()
{
	local URL="$1"
	[ -n "$quiet" ] && return 0  # Skip check in quiet mode

	local last_modified="$(url_get_header "$URL" "Last-Modified")"
	if [ -z "$last_modified" ] ; then
		info "Warning: Server did not provide Last-Modified header, time-stamps turned off"
	fi
}

# download to default name of to $2
url_sget()
{
    local URL="$1"
    local res
    if [ "$2" = "/dev/stdout" ] || [ "$2" = "-" ] ; then
       scat "$1"
       return
    elif [ -n "$2" ] ; then
       if [ -n "$TIMESTAMPING" ] && [ -s "$2" ] ; then
           __curl_check_timestamp "$URL"
           download_with_mirroring __curl_download "$URL" -z "$2" --output "$2"
       else
           download_with_mirroring __curl_download "$URL" --output "$2"
       fi
       return
    fi

    local FILENAME="$(url_get_filename "$URL")"
    if [ -n "$FILENAME" ] ; then
        if [ -n "$TIMESTAMPING" ] && [ -s "$FILENAME" ] ; then
            __curl_check_timestamp "$URL"
            download_with_mirroring __curl_download "$URL" -z "$FILENAME" $CURLNAMEOPTIONS --output "$FILENAME"
        else
            download_with_mirroring __curl_download "$URL" $CURLNAMEOPTIONS --output "$FILENAME"
        fi
        return
    fi

    if [ -n "$TIMESTAMPING" ] ; then
        # Need to get filename first to use -z
        FILENAME="$(basename "$URL")"
        if [ -s "$FILENAME" ] ; then
            __curl_check_timestamp "$URL"
            download_with_mirroring __curl_download "$URL" -z "$FILENAME" $CURLFILENAMEOPTIONS
        else
            download_with_mirroring __curl_download "$URL" $CURLFILENAMEOPTIONS
        fi
    else
        download_with_mirroring __curl_download "$URL" $CURLFILENAMEOPTIONS
    fi
}

url_pget()
{
    #[ -n "$USEOUTPUTDIR" ] || fatal "USEOUTPUTDIR is not set"
    # curl needs -O before each URL for parallel downloads
    local args=""
    local URL
    for URL in "$@" ; do
        args="$args $CURLFILENAMEOPTIONS $URL"
    done
    __curl_download --parallel $args
}

# Download file with mirror fallback (try each URL until success)
sget_with_mirrors()
{
    local URL
    for URL in "$@" ; do
        __curl_download $CURLFILENAMEOPTIONS "$URL" && return 0
    done
    return 1
}

url_get_response()
{
    local URL="$1"
    local answer
    # Don't use -C - for header requests
    answer="$(quiet=1 __curl --max-time 20 --retry 0 -LI "$URL" 2>&1 | sed -e 's/\r$//' -e 's/ $//')"
    # HTTP/1.1 405 Method Not Allowed
    # HTTP/1.1 404 Not Found
    if echo "$answer" | grep -q "^HTTP/[12.]* 40[45]" ; then
        quiet=1 __curl --max-time 20 --retry 0 -L -D - -o /dev/null -r0-0 "$URL" 2>&1 | sed -e 's/\r$//' -e 's/ $//'
        return
    fi
    echo "$answer"
}

elif [ "$EGET_BACKEND" = "aria2" ] ; then
__aria2()
{
    [ "$USEOUTPUTDIR" ] && set -- -d "$USEOUTPUTDIR" "$@"
    [ "$showprogress" ] && set -- --show-console-readout=true "$@"
    # --show-progress overrides --quiet for aria2
    [ "$quiet" ] && [ -z "$showprogress" ] && set -- --quiet=true "$@"
    if [ "$READTIMEOUT_VALUE" ] ; then
        docmd timeout "${READTIMEOUT_VALUE}s" $ARIA2 $EGET_ARIA2_OPTIONS "$@"
    else
        docmd $ARIA2 $EGET_ARIA2_OPTIONS "$@"
    fi
}

# aria2 wrapper for downloads (adds --continue)
__aria2_download()
{
    [ -n "$CONTINUE" ] && set -- --continue=true "$@"
    [ "$MAXSIZE_VALUE" ] && set -- --header="Range: bytes=0-$(($MAXSIZE_VALUE - 1))" "$@"
    __aria2 "$@"
}

# put remote content to stdout
url_scat()
{
    # aria2 -o - creates file named "-", not stdout output, fallback to wget
    local URL="$1"
    download_with_mirroring __wget "$URL" -O- && return
    local RES=$?
    [ -n "$quiet" ] || return $RES
    unset_quiet
    download_with_mirroring __wget "$URL" -O-
}

# download to default name of to $2
url_sget()
{
    local URL="$1"
    if [ "$2" = "/dev/stdout" ] || [ "$2" = "-" ] ; then
       scat "$URL"
       return
    elif [ -n "$2" ] ; then
       # aria2 -o is relative to the download dir (-d), so split the path
       local OUTDIR="$(dirname "$2")"
       local OUTNAME="$(basename "$2")"
       if [ -n "$TIMESTAMPING" ] ; then
           __timestamping_download "$URL" "$2" "download_with_mirroring __aria2_download -x1 -s1 --allow-piece-length-change=false --allow-overwrite=true -d \"$OUTDIR\" -o \"$OUTNAME\" \"$URL\""
       else
           download_with_mirroring __aria2_download -x1 -s1 --allow-piece-length-change=false --allow-overwrite=true -d "$OUTDIR" -o "$OUTNAME" "$URL"
       fi
       return
    fi

    # No explicit output file
    if [ -n "$TIMESTAMPING" ] ; then
        # Get filename first for timestamping
        local FILENAME="$(url_get_filename "$URL")"
        [ -z "$FILENAME" ] && FILENAME="$(basename "$URL")"
        __timestamping_download "$URL" "$FILENAME" "download_with_mirroring __aria2_download --allow-overwrite=true \"$URL\""
    else
        download_with_mirroring __aria2_download --allow-overwrite=true "$URL"
    fi
}

url_pget()
{
    #[ -n "$USEOUTPUTDIR" ] || fatal "USEOUTPUTDIR is not set"
    echo "$@" | xargs -n1 | download_with_mirroring __aria2_download --allow-overwrite=true -i-
}

# Download file from multiple mirrors simultaneously (TAB-separated for aria2)
sget_with_mirrors()
{
    # aria2 supports multiple URLs for same file separated by TAB
    local tab_urls="$(echo "$@" | tr ' ' '\t')"
    echo "$tab_urls" | __aria2_download -i-
}

# use __wget for headers (aria2 doesn't support this natively)
url_get_response()
{
	__wget_url_get_response "$@"
}

elif [ "$EGET_BACKEND" = "axel" ] ; then
__axel()
{
    [ "$USERAGENT" ] && set -- --user-agent="$USERAGENT" "$@"
    [ "$nosslcheck" ] && set -- --insecure "$@"
    [ "$HEADER_VALUE" ] && set -- --header="$HEADER_VALUE" "$@"
    [ "$TIMEOUT_VALUE" ] && set -- --timeout="$TIMEOUT_VALUE" "$@"
    # --show-progress overrides --quiet for axel
    [ "$quiet" ] && [ -z "$showprogress" ] && set -- --quiet "$@"
    [ "$FORCEIPV" ] && set -- "$FORCEIPV" "$@"
    # Note: axel doesn't support output directory, only output file (-o)
    if [ "$READTIMEOUT_VALUE" ] ; then
        docmd timeout "${READTIMEOUT_VALUE}s" $AXEL $EGET_AXEL_OPTIONS "$@"
    else
        docmd $AXEL $EGET_AXEL_OPTIONS "$@"
    fi
}

# axel wrapper for downloads
# Note: axel auto-continues if state file (.st) exists, no explicit flag needed
__axel_download()
{
    [ "$MAXSIZE_VALUE" ] && set -- --header="Range: bytes=0-$(($MAXSIZE_VALUE - 1))" "$@"
    __axel "$@"
}

# Remove target file and state file before download (axel can't overwrite)
__axel_clean()
{
    local target="$1"
    rm -f "$target" "$target.st" 2>/dev/null
}

# put remote content to stdout
url_scat()
{
    # axel doesn't support stdout output, fallback to wget
    local URL="$1"
    download_with_mirroring __wget "$URL" -O- && return
    local RES=$?
    [ -n "$quiet" ] || return $RES
    unset_quiet
    download_with_mirroring __wget "$URL" -O-
}

# download to default name of to $2
url_sget()
{
    local URL="$1"
    if [ "$2" = "/dev/stdout" ] || [ "$2" = "-" ] ; then
       scat "$URL"
       return
    elif [ -n "$2" ] ; then
       if [ -n "$TIMESTAMPING" ] ; then
           __timestamping_download "$URL" "$2" "download_with_mirroring __axel_download --alternate -o \"$2\" \"$URL\""
       else
           # axel can't overwrite, clean first
           __axel_clean "$2"
           download_with_mirroring __axel_download --alternate -o "$2" "$URL"
       fi
       return
    fi

    # No explicit output file - get filename from URL
    local FILENAME="$(url_get_filename "$URL")"
    [ -z "$FILENAME" ] && FILENAME="$(basename "$URL")"
    if [ -n "$TIMESTAMPING" ] ; then
        __timestamping_download "$URL" "$FILENAME" "download_with_mirroring __axel_download --alternate \"$URL\""
    else
        # axel can't overwrite, clean first
        __axel_clean "$FILENAME"
        download_with_mirroring __axel_download --alternate "$URL"
    fi
}

url_pget()
{
    #[ -n "$USEOUTPUTDIR" ] || fatal "USEOUTPUTDIR is not set"
    # axel doesn't support output directory, use cd workaround
    local URL FILENAME
    local oldpwd="$PWD"
    cd "$USEOUTPUTDIR" || return 1
    for URL in "$@" ; do
        # axel can't overwrite, clean first
        FILENAME="$(basename "$URL")"
        __axel_clean "$FILENAME"
        download_with_mirroring __axel_download --alternate "$URL"
    done
    cd "$oldpwd"
}

# Download file from multiple mirrors simultaneously (axel supports multiple URLs)
sget_with_mirrors()
{
    # axel doesn't support output directory, use cd workaround
    local oldpwd="$PWD"
    [ -n "$USEOUTPUTDIR" ] && { cd "$USEOUTPUTDIR" || return 1; }
    # axel can't overwrite, clean first (all URLs point to same file)
    __axel_clean "$(basename "$1")"
    __axel_download --alternate "$@"
    [ -n "$USEOUTPUTDIR" ] && cd "$oldpwd"
}

# use __wget for headers (axel doesn't support this natively)
url_get_response()
{
	__wget_url_get_response "$@"
}

elif [ "$EGET_BACKEND" = "rsync" ] ; then

__rsync()
{
    local opts=""
    [ -n "$quiet" ] && opts="$opts -q"
    [ -n "$verbose" ] && opts="$opts -v"
    [ -n "$TIMESTAMPING" ] && opts="$opts -u"
    docmd $RSYNC $opts $EGET_RSYNC_OPTIONS "$@"
}

# put remote content to stdout
url_scat()
{
    local URL="$1"
    # rsync can't output to stdout, use temp file
    local tmpfile="$(mktemp)"
    __rsync "$URL" "$tmpfile" && cat "$tmpfile"
    local res=$?
    rm -f "$tmpfile"
    return $res
}

# download to default name or to $2
url_sget()
{
    local URL="$1"
    if [ "$2" = "/dev/stdout" ] || [ "$2" = "-" ] ; then
        scat "$URL"
        return
    elif [ -n "$2" ] ; then
        __rsync "$URL" "$2"
        return
    fi
    # Download to current directory with original name
    __rsync "$URL" .
}

url_pget()
{
    local URL
    local destdir="${USEOUTPUTDIR:-.}"
    for URL in "$@" ; do
        __rsync "$URL" "$destdir/"
    done
}

# rsync doesn't support HTTP headers
url_get_response()
{
    warning "rsync:// does not support HTTP headers"
    return 1
}

url_get_filename()
{
    basename "$1"
}

url_get_real_url()
{
    echo "$1"
}

else
    fatal "Unknown EGET_BACKEND '$EGET_BACKEND', logical error."
fi

url_speedtest()
{
    local URL="$1"
    local timeout="${READTIMEOUT_VALUE:-3}"
    local count="${SPEEDTEST_COUNT:-3}"
    local total_size
    local measurements=""
    local i speed

    # Get file size for progress display
    total_size=$(url_get_size "$URL")

    i=0
    while [ "$i" -lt "$count" ] ; do
        i=$(($i + 1))
        [ -n "$verbose" ] && echo "Measurement $i/$count..." >&2
        speed=$(__speedtest_single "$URL" "$timeout" "$total_size")
        measurements="$measurements $speed"
        [ -n "$verbose" ] && echo "  Speed: ${speed} MB/s" >&2
    done

    local avg_speed=$(__calc_avg_filtered "$measurements")

    if [ -n "$TSV" ] ; then
        printf '%s\t%s\n' "$URL" "$avg_speed"
    else
        echo "URL: $URL"
        [ -n "$verbose" ] && echo "Measurements:$measurements MB/s"
        echo "Average Speed: ${avg_speed} MB/s"
    fi
}


# Common code for both wget and curl and aria2 (http related)
if [ "$EGET_BACKEND" = "wget" ] || [ "$EGET_BACKEND" = "curl" ] || [ "$EGET_BACKEND" = "aria2" ] || [ "$EGET_BACKEND" = "axel" ] ; then

url_get_headers()
{
    local URL="$1"
    url_get_response "$URL" | grep -i "^[[:alpha:]].*: "
}

url_check_accessible()
{
    local URL="$1"
    url_get_response "$URL" | grep "HTTP/[12]" | tail -n1 | grep -q -w "200\|404"
}

url_check_available()
{
    local URL="$1"
    url_get_response "$URL" | grep "HTTP/[12]" | tail -n1 | grep -q -w "200"
}

url_get_header()
{
    local URL="$1"
    local HEADER="$2"
    url_get_headers "$URL" | grep -i "^$HEADER: " | sed -e "s|^$HEADER: ||i"
}

url_get_size()
{
    url_get_header "$1" "content-length"
}

url_get_raw_real_url()
{
    local URL="$1"

    ! is_httpurl "$URL" && echo "$URL" && return

    # don't check location if we have made form of the URL
    [ -n "$MADEURL" ] && [ "$MADEURL" = "$URL" ] && echo "$URL" && return

    local loc base="$URL"
    local redirect_count=0
    local max_redirects=10
    # follow redirect chain in order, updating base URL at each step
    for loc in $(url_get_header "$URL" "Location" | sed -e 's| .*||') ; do
        redirect_count=$(($redirect_count + 1))
        if [ "$redirect_count" -gt "$max_redirects" ] ; then
            echo "Warning: too many redirects (>$max_redirects) for $URL" >&2
            break
        fi
        # add protocol if missed
        if is_protocol_relative_url "$loc" ; then
            loc="$(echo "$base" | sed -e 's|//.*||')$loc"
        fi
        # construct full url from relative Location using current base host
        if is_abs_path "$loc" ; then
            loc="$(concatenate_url_and_filename "$(get_host_only "$base")" "$loc")" #"
        fi
        base="$loc"
    done

    echo "$base"
}

url_get_real_url()
{
    local URL="$1"
    local loc
    loc="$(url_get_raw_real_url "$URL")"

    # we need stay with original url due redirect tags
    if ! is_strange_url "$loc" ; then
        echo "$loc"
        return
    fi

    echo "$URL"
}

url_get_filename()
{
    local URL="$1"

    ! is_httpurl "$URL" && basename "$URL" && return

    local filename

    # See https://www.cpcwood.com/blog/5-aws-s3-utf-8-content-disposition
    # Per RFC 6266 Section 4.3, strip path components from filename
    # (servers may send Windows-style paths with backslashes)
    local cd="$(url_get_header "$URL" "Content-Disposition")"
    if echo "$cd" | grep -qi "filename\*= *UTF-8" ; then
        #Content-Disposition: attachment; filename="unityhub-amd64-3.3.0.deb"; filename*=UTF-8''"unityhub-amd64-3.3.0.deb"
        #Content-Disposition: attachment; filename*=UTF-8''t1client-standalone-4.5.28.0-1238402-Release.deb; filename="t1client-standalone-4.5.28.0-1238402-Release.deb"
        filename="$(echo "$cd" | grep -i "filename\*= *UTF-8" | tail -n1 | sed -e "s|.*filename\*= *UTF-8''||i" -e 's|^"||' -e 's|";$||' -e 's|"$||' -e 's|; filename=.*||')"
        filename="$(echo "$filename" | sed -e 's|.*[/\\]||' -e 's|.*%5[cC]||' -e 's|.*%2[fF]||')"
        [ "$filename" != "unspecified" ] && echo "$filename" && return
    fi
    if echo "$cd" | grep -qi "filename=" ; then
        #Content-Disposition: attachment; filename=postman-linux-x64.tar.gz
        #content-disposition: attachment; filename="code-1.77.1-1680651749.el7.x86_64.rpm"
        filename="$(echo "$cd" | grep -i "filename=" | tail -n1 | sed -e 's|.*filename= *||i' -e 's|^"||' -e 's|";.*||' -e 's|"$||')"
        filename="$(echo "$filename" | sed -e 's|.*[/\\]||')"
        [ "$filename" != "unspecified" ] && echo "$filename" && return
    fi

    local loc="$(url_get_raw_real_url "$URL")"
    # signed CDN redirects (e.g. GitHub release assets) put a UUID in the path
    # and the real filename in a query parameter — fall back to original URL
    if is_strange_url "$loc" ; then
        loc="$URL"
    fi

    # hack for redirect to the main page (root URL with no filename)
    if echo "$loc" | grep -qE '^https?://[^/]+/?$' ; then
        loc=""
    fi

    # If real URL resolution failed, fallback to original URL
    [ -n "$loc" ] || loc="$URL"

    if is_strange_url "$loc" ; then
        loc="$(echo "$loc" | sed -e "s|\?.*||")"
    fi

    [ -n "$loc" ] || return
    filename="$(basename "$loc")"
    [ "$filename" = "redirect" ] && return 1
    echo "$filename"
}

fi


if [ -n "$ipfs_mode" ] && [ -n "$EGET_IPFS_DB" ] &&  ! is_ipfsurl "$1"  ; then

download_to_ipfs()
{
    local URL="$1"
    local res
    #res="$(url_scat "$URL" | ipfs_put )" || return
    #res="$(echo "$res" | grep "^added Qm")" || return 1
    #CID="$(echo "$res" | cut -f2 -d" ")"
    # with -q to disable progress (mixed with download progress)
    res="$(url_scat "$URL" | ipfs_put -q)" || return
    is_ipfs_hash "$res" || return 1
    echo "$res"
}

# put remote content to stdout
scat()
{
    local URL="$1"
    url_scat "$URL"

    # It is list only function. Don't save to IPFS
    return

    ###################

    local CID="$(get_cid_by_url "$URL")"
    if [ -n "$CID" ] && [ -z "$EGET_IPFS_FORCE_LOAD" ] ; then
        info "$URL -> $CID"
        ipfs_cat "$CID"
        return
    fi

    CID="$(download_to_ipfs "$URL")" || return

    ipfs_cat "$CID" || return

    local FN="$(url_get_filename "$URL")" || return

    put_cid_and_url "$URL" "$CID" "$FN"
}

# download to default name of to $2
sget()
{
    local URL="$1"
    local TARGET="$2"

    if [ -n "$GETFILENAME" ] ; then
        get_filename "$URL"
        return
    fi

    if [ -n "$GETFILESIZE" ] ; then
        url_get_size "$URL"
        return
    fi

    local REALURL="$(get_real_url "$URL")" || return

    if [ -n "$GETREALURL" ] ; then
        echo "$REALURL"
        return
    fi

    # skip ipfs for cat
    if [ "$TARGET" = "/dev/stdout" ] || [ "$TARGET" = "-" ] ; then
       url_scat "$URL"
       return
    fi

    # Check if target file exists (unless --force, -c, or -N is used)
    if [ -n "$TARGET" ] && [ -f "$TARGET" ] ; then
        if [ -n "$TIMESTAMPING" ] ; then
            # -N: handled by backend timestamping logic
            :
        elif [ -n "$CONTINUE" ] ; then
            # -c: pass to backend for resume
            :
        elif [ -n "$FORCEOVERWRITE" ] ; then
            # --force: will overwrite
            :
        else
            fatal "File '$TARGET' already exists. Use --force to overwrite, -c to continue, or -N for timestamping."
        fi
    fi

    #if is_strange_url "$REALURL" ; then
    #    info "Just download strange URL $REALURL, skipping IPFS"
    #    url_sget "$REALURL" "$TARGET"
    #    return
    #fi

    local CID="$(get_cid_by_url "$REALURL")"
    if [ -n "$CID" ] && [ -z "$EGET_IPFS_FORCE_LOAD" ] ; then

        if [ -n "$GETIPFSCID" ] ; then
            echo "$CID"
            return
        fi

        if [ -n "$GETFILENAME" ] ; then
            get_filename_by_cid "$CID"
            return
        fi

        if [ -n "$GETREALURL" ] ; then
            get_url_by_cid "$CID"
            return
        fi

        if [ -z "$TARGET" ] ; then
            # TODO: in some cases we can get name from URL...
            TARGET="$(get_filename_by_cid "$CID")"
            if [ -z "$TARGET" ] ; then
                TARGET="$CID"
            fi
            # Check if target file exists (TARGET was just determined from CID)
            if [ -f "$TARGET" ] ; then
                if [ -z "$TIMESTAMPING" ] && [ -z "$CONTINUE" ] && [ -z "$FORCEOVERWRITE" ] ; then
                    fatal "File '$TARGET' already exists. Use --force to overwrite, -c to continue, or -N for timestamping."
                fi
            fi
        fi
        [ "$URL" = "$REALURL" ] && info "$URL -> $CID -> $TARGET" || info "$URL -> $REALURL -> $CID -> $TARGET"
        ipfs_get "$CID" "$TARGET" && return

        # fail get from IPFS, fallback
        url_sget "$REALURL" "$TARGET"
        return
    fi


    # download and put to IPFS
    local FN="$(url_get_filename "$REALURL")" || return
    if [ -z "$TARGET" ] ; then
        TARGET="$FN"
        # Check if target file exists (TARGET was just determined from URL)
        if [ -f "$TARGET" ] ; then
            if [ -z "$TIMESTAMPING" ] && [ -z "$CONTINUE" ] && [ -z "$FORCEOVERWRITE" ] ; then
                fatal "File '$TARGET' already exists. Use --force to overwrite, -c to continue, or -N for timestamping."
            fi
        fi
    fi

    if [ -n "$GETIPFSCID" ] ; then
         # add to IPFS and print out CID
         CID="$(ipfs_put --progress "$REALURL")" || return
         echo "$CID"
         return
    fi

    # download file and add to IPFS
    url_sget "$REALURL" "$TARGET" || return

    if is_html_file "$TARGET" ; then
        fatal "Downloaded '$TARGET' is an HTML page, not a file (server redirected to a landing/error page?). Not adding to IPFS."
    fi

    # don't do ipfs put when gateway is using
    [ "$ipfs_mode" = "gateway" ] && return

    CID="$(ipfs_put --progress "$TARGET")" || return

    put_cid_and_url "$REALURL" "$CID" "$FN"
}

check_url_is_available()
{
    local URL="$1"
    local REALURL="$(get_real_url "$URL")" || return
    local CID="$(get_cid_by_url "$REALURL")"
    if [ -n "$CID" ] ; then
        [ "$URL" = "$REALURL" ] && info "$URL -> $CID" || info "$URL -> $REALURL -> $CID"
        ipfs_check "$CID"
        return
    fi

    CID="$(download_to_ipfs "$REALURL")" || return

    local FN="$(url_get_filename "$REALURL")" || return
    ipfs_cat "$CID" >/dev/null || return
    put_cid_and_url "$REALURL" "$CID" "$FN"
}

check_url_is_accessible()
{
    check_url_is_available "$@"
}

get_filename()
{
    url_get_filename "$1"
}

get_real_url()
{
    url_get_real_url "$1"
}

else
scat()
{
    url_scat "$@"
}

sget()
{
    local URL="$1"
    local TARGET="$2"

    if [ -n "$GETFILENAME" ] ; then
        get_filename "$URL"
        return
    fi

    if [ -n "$GETFILESIZE" ] ; then
        url_get_size "$URL"
        return
    fi

    if [ -n "$GETREALURL" ] ; then
        get_real_url "$URL"
        return
    fi

    # Skip check for stdout
    if [ "$TARGET" = "/dev/stdout" ] || [ "$TARGET" = "-" ] ; then
        url_sget "$@"
        return
    fi

    # Check if target file exists (unless --force, -c, or -N is used)
    # When TARGET is not specified, determine it from URL
    local TARGET_FROM_URL=""
    if [ -z "$TARGET" ] ; then
        TARGET_FROM_URL="$(url_get_filename "$URL")"
        TARGET="$TARGET_FROM_URL"
    fi
    if [ -n "$TARGET" ] && [ -f "$TARGET" ] ; then
        if [ -z "$TIMESTAMPING" ] && [ -z "$CONTINUE" ] && [ -z "$FORCEOVERWRITE" ] ; then
            fatal "File '$TARGET' already exists. Use --force to overwrite, -c to continue, or -N for timestamping."
        fi
        # With --force and no explicit -O, delete file so wget won't create .1
        if [ -n "$FORCEOVERWRITE" ] && [ -n "$TARGET_FROM_URL" ] ; then
            rm -f "$TARGET"
        fi
    fi

    # Use normalized filename from Content-Disposition via -O
    # (wget/curl may save with raw path separators otherwise, see RFC 6266 Section 4.3)
    if [ -n "$TARGET_FROM_URL" ] ; then
        url_sget "$URL" "$TARGET"
    else
        url_sget "$@"
    fi
}

# Filter stdin: strip whitespace, skip empty lines and comments
__filter_comments()
{
	local line
	while IFS= read -r line ; do
		line="$(echo "$line" | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//')"
		[ -z "$line" ] && continue
		case "$line" in \#*) continue ;; esac
		echo "$line"
	done
}

# Read URLs from file, skip empty lines and comments
read_urls_from_file()
{
	local file="$1"

	if [ "$file" = "-" ] ; then
		__filter_comments
	else
		[ ! -f "$file" ] && fatal "Error: input file '$file' not found"
		[ ! -r "$file" ] && fatal "Error: input file '$file' is not readable"
		__filter_comments < "$file"
	fi
}

pget()
{
    url_pget "$@"
}

check_url_is_accessible()
{
    url_check_accessible "$@"
}

check_url_is_available()
{
    url_check_available "$@"
}

get_filename()
{
    url_get_filename "$1"
}

get_real_url()
{
    url_get_real_url "$1"
}

fi


get_github_urls()
{
    # https://github.com/OWNER/PROJECT
    local owner="$(echo "$1" | sed -e "s|^https://github.com/||" -e "s|/.*||")" #"
    local project="$(echo "$1" | sed -e "s|^https://github.com/$owner/||" -e "s|/.*||")" #"
    [ -n "$owner" ] || fatal "Can't get owner from $1"
    [ -n "$project" ] || fatal "Can't get project from $1"
    local URL="https://api.github.com/repos/$owner/$project/releases"
    # api sometime returns unformatted json
    scat "$URL" | sed -e 's|,\(["{]\)|,\n\1|g' | \
        grep -i -o -E '"browser_download_url": *"https://.*"' | cut -d'"' -f4
}

# drop file path from URL
get_host_only()
{
    echo "$1/" | grep -Eo '(.*://[^/]+)'
}

concatenate_url_and_filename()
{
    local url="$(echo "$1" | sed -e 's|/*$||' )"
    local fn="$(echo "$2" | sed -e 's|^/*||' )"
    echo "$url/$fn"
}

# MADEURL filled with latest made URL as flag it is end form of URL
MADEURL=''

# Args: URL filename
make_fileurl()
{
    local url="$1"
    local fn="$2"
    local abs_path=''

    # detect absolute path before stripping leading slashes
    is_abs_path "$fn" && abs_path=1

    fn="$(echo "$fn" | sed -e 's|^./||' -e 's|^/*||')"

    if is_fileurl "$url" ; then
        # if it is url
        :
    elif is_rsyncurl "$url" || is_sshurl "$url" ; then
        # rsync/ssh URLs: just ensure trailing slash
        url="$(echo "$url" | sed 's|/*$|/|')"
    elif [ -n "$abs_path" ] ; then
        # if there is file path from the root of the site
        url="$(get_host_only "$url")"
    elif ! have_end_slash_or_php_parametr "$url" ; then
        url="$(dirname "$url")"
    fi

    MADEURL="$(concatenate_url_and_filename "$url" "$fn")"
    echo "$MADEURL"
}

get_urls()
{
    if is_fileurl "$URL" ; then
        ls -1 "$(path_from_url "$URL")"
        return
    fi

    # rsync directory listing
    if is_rsyncurl "$URL" || is_sshurl "$URL" ; then
        $RSYNC --list-only "$URL" 2>/dev/null | awk '{print $NF}'
        return
    fi

    local content
    content="$(scat "$URL")"

    # Detect format: HTML (contains <) or ls -l (FTP directory listing from curl)
    if echo "$content" | grep -q '<' ; then
        # HTML format (wget FTP, HTTP): parse href attributes
        echo "$content" | sed -e 's|<|<\n|g' -e 's|data-file=|href=|g' -e "s|href=http|href=\"http|g" -e "s|>|\">|g" -e "s|'|\"|g" | \
             grep -i -o -E 'href="(.+)"' | sed -e 's|&amp;|\&|' | cut -d'"' -f2 | sed -e 's|^ *||g' -e 's| *$||g' | grep -v '^\.\.\?/\?$'
    else
        # ls -l format (curl FTP): extract last field (filename)
        echo "$content" | awk '{print $NF}'
    fi
}

# Check that URL is provided (unless using -i|--input-file)
[ -z "$INPUTFILE" ] && [ -z "$1" ] && fatal "Error: URL is required"

if [ -n "$CHECKURL" ] ; then
    #set_quiet
    URL="$1"
    check_url_is_available "$URL"
    res=$?
    if [ -n "$verbose" ] ; then
        [ "$res" = "0" ] && echo "$URL is accessible via network and file exists" || echo "$URL is NOT accessible via network or file does not exist"
    fi
     return $res
fi

if [ -n "$CHECKSITE" ] ; then
    #set_quiet
    URL="$1"
    check_url_is_accessible "$URL"
    res=$?
    if [ -n "$verbose" ] ; then
        [ "$res" = "0" ] && echo "$URL is accessible via network" || echo "$URL is NOT accessible via network"
    fi
     return $res
fi

if [ -n "$GETRESPONSE" ] ; then
    url_get_response "$1"
    return
fi

if [ -n "$SPEEDTEST" ] ; then
    URL="$1"
    if ! check_url_is_available "$URL" ; then
        [ -n "$verbose" ] && echo "$URL is NOT accessible via network or file does not exist" >&2
        exit 1
    fi
    url_speedtest "$URL"
    return
fi

# separate part for github downloads
is_github_url()
{
    case "$1" in
        https://github.com/*/blob/*|https://github.com/*/download/*) return 1 ;;
        https://github.com/*) return 0 ;;
    esac
    return 1
}

if is_github_url "$1" && [ -n "$2" ] ; then
    MASK="$2"

    if [ -n "$LISTONLY" ] ; then
        get_github_urls "$1" | filter_glob "$MASK" | filter_order
        return
    fi

    ERROR=0
    for fn in $(get_github_urls "$1" | filter_glob "$MASK" | filter_order) ; do
        MADEURL="$fn" # mark it is the end form of the URL
        sget "$fn" "$TARGETFILE" || ERROR=1
        [ -n "$TARGETFILE" ] && [ "$ERROR" = "0" ] && break
    done
    return
fi

# separate part for Yandex.Disk downloads
is_yadisk_url()
{
    case "$1" in
        https://disk.yandex.ru/d/*|https://yadi.sk/d/*) return 0 ;;
    esac
    return 1
}

# Get direct download URL from Yandex.Disk public link
get_yadisk_download_url()
{
    local PUBLIC_URL="$1"
    local API_URL="https://cloud-api.yandex.net/v1/disk/public/resources/download?public_key=$PUBLIC_URL"
    local RESPONSE
    RESPONSE="$(scat "$API_URL")" || fatal "Can't get download URL from Yandex.Disk API"
    # extract href from JSON: {"href": "https://..."}
    echo "$RESPONSE" | sed -e 's/.*"href" *: *"//;s/".*//'
}

# Get filename from Yandex.Disk public link metadata
get_yadisk_filename()
{
    local PUBLIC_URL="$1"
    local API_URL="https://cloud-api.yandex.net/v1/disk/public/resources?public_key=$PUBLIC_URL"
    local RESPONSE
    RESPONSE="$(scat "$API_URL")" || return 1
    # extract name from JSON: {"name": "filename.ext", ...}
    echo "$RESPONSE" | sed -e 's/.*"name" *: *"//;s/".*//'
}

if is_yadisk_url "$1" ; then
    [ -n "$2" ] && fatal "too many args when Yandex.Disk URL used: extra '$2' arg"

    if [ -n "$GETFILENAME" ] ; then
        get_yadisk_filename "$1"
        return
    fi

    DOWNLOAD_URL="$(get_yadisk_download_url "$1")"
    [ -n "$DOWNLOAD_URL" ] || fatal "Can't get download URL for $1"

    if [ -n "$LISTONLY" ] ; then
        echo "$DOWNLOAD_URL"
        return
    fi

    if [ -z "$TARGETFILE" ] ; then
        TARGETFILE="$(get_yadisk_filename "$1")"
    fi

    MADEURL="$DOWNLOAD_URL"
    sget "$DOWNLOAD_URL" "$TARGETFILE"
    return
fi

if is_ipfsurl "$1" ; then
    [ -n "$2" ] && fatal "too many args when ipfs://Qm... used: extra '$2' arg"
    sget "$1" "$TARGETFILE"
    return
fi

SEPMASK=""
# if mask is the second arg
if [ -n "$2" ] ; then
    URL="$1"
    MASK="$2"
    SEPMASK="$2"
else
    if [ -n "$NOGLOB" ] || have_end_slash_or_php_parametr "$1" || is_rsyncurl "$1" || is_sshurl "$1" ; then
        URL="$1"
        MASK=""
    else
        # drop mask part
        URL="$(dirname "$1")/"
        # wildcards allowed only in the last part of path
        MASK=$(basename "$1")
    fi

fi

# Process input file if specified
if [ -n "$INPUTFILE" ] ; then
	# Set output dir to current dir if not specified
	[ -z "$USEOUTPUTDIR" ] && USEOUTPUTDIR="."

	# Read URLs from file
	URLS="$(read_urls_from_file "$INPUTFILE")"
	[ -z "$URLS" ] && fatal "Error: no valid URLs found in input file"

	# Process each line separately (each line = one file, possibly with mirrors)
	echo "$URLS" | while IFS= read -r line ; do
		[ -z "$line" ] && continue
		# Each line may contain multiple URLs (mirrors) separated by spaces
		sget_with_mirrors $line
	done
	exit
fi

is_wildcard()
{
    case "$1" in *[*]*|*\[*|*\]*) return 0 ;; esac
    return 1
}

if [ -z "$NOGLOB" ] && is_wildcard "$URL" ; then
    fatal "Error: there are globbing symbols (*[]) in $URL. It is allowed only for mask part"
fi

if is_url "$MASK" ; then
    #[ -z "$USEOUTPUTDIR" ] && fatal "eget supports only one URL as argument by default, use --output-dir to download in parallel"
    [ -z "$USEOUTPUTDIR" ] && USEOUTPUTDIR="."
fi

# if more than one file or if --output-dir is used
if [ -n "$USEOUTPUTDIR" ] ; then
    if [ -n "$TIMESTAMPING" ] ; then
        fatal "Error: --timestamping is not supported with --output-dir (parallel downloads)"
    fi
    pget "$@"
    return
else
    [ -n "$3" ] && fatal "too many args: extra '$3'. May be you need use quotes for arg with wildcards."
fi

if [ -n "$LISTONLY" ] ; then
    for fn in $(get_urls | filter_glob "$MASK" | filter_order) ; do
        is_url "$fn" && echo "$fn" && continue
        make_fileurl "$URL" "$fn"
    done
    return
fi

# If there is no wildcard symbol like asterisk, just download
if [ -z "$SEPMASK" ] && ! is_wildcard "$MASK" ; then
    sget "$1" "$TARGETFILE"
    return
fi

ERROR=0
for fn in $(get_urls | filter_glob "$MASK" | filter_order) ; do
    is_url "$fn" || fn="$(make_fileurl "$URL" "$fn" )" #"
    sget "$fn" "$TARGETFILE" || ERROR=1
    [ -n "$TARGETFILE" ] && [ "$ERROR" = "0" ] && break
done
 return $ERROR
}
################# end of incorporated bin/tools_eget #################


################# incorporate bin/tools_erc #################
internal_tools_erc()
{
#!/bin/bash
#
# Copyright (C) 2013-2015, 2017, 2020, 2023, 2026  Etersoft
# Copyright (C) 2013-2015, 2017, 2020, 2023, 2026  Vitaly Lipatov <lav@etersoft.ru>
#
# This program is free software: you can redistribute it and/or modify
# it under the terms of the GNU Affero General Public License as published by
# the Free Software Foundation, either version 3 of the License, or
# (at your option) any later version.
#
# This program is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
# GNU Affero General Public License for more details.
#
# You should have received a copy of the GNU Affero General Public License
# along with this program. If not, see <http://www.gnu.org/licenses/>.
#

PROGDIR=$(dirname "$0")
[ "$PROGDIR" = "." ] && PROGDIR=$(pwd)
ERCAT="$PROGDIR/$(basename "$0" | sed 's|erc$|ercat|')"

# will replaced to /usr/share/erc during install
SHAREDIR=$(dirname "$0")

load_helper()
{
    local CMD="$SHAREDIR/$1"
    [ -r "$CMD" ] || fatal "Have no $CMD helper file"
    . "$CMD"
}

load_helper erc-sh-functions
load_helper erc-sh-archive

check_tty

# 1.zip tar:  -> 1.tar
build_target_name()
{
	is_target_format $2 && echo $(dirname "$1")/$(get_archive_name "$1").${2/:/} && return
	echo "$1"
        return 1
}


# TODO: list of $HAVE_7Z supported (see list_formats)

# target file1 [file2...]
create_archive()
{
	local arc="$1"
	shift
	if have_patool ; then
		docmd patool $verbose create "$arc" "$@"
		return
	fi

	# FIXME: get type by ext only
	local type="$(get_archive_type "$arc")"
	case "$type" in
		tar)
			#run_7z a -l $arc "$@"
			docmd tar cvf "$arc" "$@"
			;;
		*)
			# https://bugzilla.altlinux.org/49852
			# FIXME: creating .tar.* (.tar.gz) is not supported
			run_7z a -snl "$arc" "$@"
			#fatal "Not yet supported creating of $type archives"
			;;
	esac
}

# Extract archive with 7z into subdir
__7z_snld_flag=""
__7z_snld_checked=""

# Get -snld flag if supported (7z 25.01+ rejects symlinks with ../ by default)
get_7z_snld()
{
	if [ -z "$__7z_snld_checked" ] ; then
		__7z_snld_checked=1
		local ver
		ver=$(run_7z 2>&1 | sed -n 's/.*[Zz]ip.*[[:space:]]\([0-9]*\)\.\([0-9]*\).*/\1\2/p' | head -1)
		[ "${ver:-0}" -ge 2501 ] && __7z_snld_flag="-snld"
	fi
	echo $__7z_snld_flag
}

extract_7z_to_subdir()
{
	local arc="$1"
	local subdir="$2"
	mkdir -p "$subdir" && cd "$subdir" || fatal
	run_7z x -y $(get_7z_snld) "$arc"
}

# Extract squashfs-based archives (squashfs, snap)
extract_squashfs_image()
{
	local arc="$1"
	local subdir="$2"
	if [ -z "$ERC_USE_7Z_SQUASHFS" ] && is_command unsquashfs ; then
		docmd unsquashfs -no-xattrs -d "$subdir" "$arc"
	else
		extract_7z_to_subdir "$arc" "$subdir"
	fi
}

# Extract makeself payload as tar stream to stdout
extract_makeself_tar()
{
	local arc="$1"

	# Extract header line count
	# New makeself (2.4+): skip="715" variable
	# Old makeself: head -n 588 (literal number)
	local lines
	lines=$(sed -n 's/^skip="\{0,1\}\([0-9]\{1,\}\)"\{0,1\}/\1/p' "$arc" | head -1)
	if [ -z "$lines" ] ; then
		lines=$(grep -am1 -oP '(?<=head -n )\d+' "$arc")
	fi
	[ -n "$lines" ] || fatal "Can't find header line count in makeself archive $arc"

	# Calculate byte offset of payload
	local offset
	offset=$(head -n "$lines" "$arc" | wc -c | tr -d " ")

	# Detect compression method for info message
	local compress
	compress=$(sed -n 's/^.*Compression: \(.*\)/\1/p' "$arc" | head -1)
	if [ -z "$compress" ] ; then
		compress=$(sed -n "s/^COMPRESS=//p" "$arc" | head -1 | tr -d "'\"")
	fi
	echo "Extracting makeself archive (compression: ${compress:-gzip}, header: $lines lines, offset: $offset bytes)" >&2

	# Extract payload, auto-detect compression via ercat
	dd if="$arc" ibs="$offset" skip=1 obs=1024 conv=sync 2>/dev/null | "$ERCAT"
}

# Extract makeself self-extracting archives (.run)
extract_makeself()
{
	local arc="$1"
	local subdir="$2"
	mkdir -p "$subdir" && cd "$subdir" || fatal
	extract_makeself_tar "$arc" | extract_tar_stdin
}

# Qt Installer Framework installers (.run) end with the magic cookie 0xc2630a1c99d668f8
is_qtifw_installer()
{
	[ "$(tail -c 8 "$1" | od -An -tx1 | tr -d ' \n')" = "f868d6991c0a63c2" ]
}

# Extract Qt Installer Framework installers: components are embedded 7z archives
# (do not run the installer, it runs the component scripts)
extract_qtifw()
{
	local arc="$1"
	local subdir="$2"
	local tdir i
	mkdir -p "$subdir" || fatal "Could not create extraction directory $subdir"
	tdir="$(mktemp -d "$(realpath "$subdir")/UXXXXXXXX")" || fatal
	run_7z x -t# -y -o"$tdir" "$arc" '*.7z' >/dev/null || fatal "Could not find components in Qt Installer Framework installer $arc"
	for i in "$tdir"/*.7z ; do
		[ -f "$i" ] || fatal "Could not find components in Qt Installer Framework installer $arc"
		run_7z x -snl $(get_7z_snld) -y -o"$subdir" "$i" >/dev/null || fatal "Could not extract component $(basename "$i") from $arc"
	done
	rm -rf "$tdir"
}

# Extract AppImage archives
extract_appimage()
{
	local arc="$1"
	local subdir="$2"
	local offset

	# A zero major version can occur in the runtime's own copy of the magic string.
	offset=$(LC_ALL=C grep -aboP 'DWARFS(?=[\x01-\x1f][\x00-\x1f])' "$arc" 2>/dev/null \
		| head -1 | cut -d: -f1)
	if [ -n "$offset" ] ; then
		mkdir -p "$subdir" || fatal "Could not create extraction directory $subdir"
		if is_command dwarfsextract && docmd dwarfsextract -i "$arc" -o "$subdir" -O "$offset" ; then
			return 0
		fi
		# uruntime includes an extractor matching the image's filesystem version.
		chmod +x "$arc" || fatal "Can't make $arc executable"
		docmd "$arc" --appimage-dwarfsextract -i "$arc" -o "$subdir" -O "$offset" --log-level error \
			|| fatal "Could not extract DwarFS filesystem from $arc"
		return
	fi

	# Try unsquashfs with offset
	if is_command unsquashfs ; then
		chmod +x "$arc" 2>/dev/null
		offset="$("$arc" --appimage-offset 2>/dev/null)"
		# Fallback: find squashfs magic (for cross-arch AppImages)
		if [ -z "$offset" ] ; then
			offset=$(LC_ALL=C grep -aboP 'hsqs' "$arc" 2>/dev/null | head -1 | cut -d: -f1)
		fi
		if [ -n "$offset" ] ; then
			if docmd unsquashfs -no-xattrs -o "$offset" -d "$subdir" "$arc" ; then
				return 0
			fi
		fi
	fi

	# Fallback to 7z
	# Note: 7zz 26+ replaces symlinks containing ".." with empty files
	# and returns exit code 2. Install squashfs-tools for full extraction.
	extract_7z_to_subdir "$arc" "$subdir"
	local ret=$?
	if [ "$ret" -ne 0 ] ; then
		fatal "7z could not fully extract AppImage (some symlinks are missing). Install squashfs-tools for better results."
	fi

	# Fallback to --appimage-extract (disabled by default)
	#if [ -x "$arc" ] || chmod +x "$arc" ; then
	#	if "$arc" --appimage-extract >/dev/null 2>&1 ; then
	#		if [ -d "squashfs-root" ] ; then
	#			[ "$subdir" != "squashfs-root" ] && mv squashfs-root "$subdir"
	#			return 0
	#		fi
	#	fi
	#fi
}

# Import a flatpak bundle into a temporary OSTree repo.
# Sets FLATPAK_REPO_DIR (caller must rm -rf it) and FLATPAK_REF.
flatpak_prepare_repo()
{
	local flatpak_file="$1"
	local operation="$2"

	is_command ostree || fatal "ostree is required to $operation flatpak files"

	FLATPAK_REPO_DIR=$(mktemp -d "$(pwd)/UXXXXXXXX")
	docmd ostree init --repo="$FLATPAK_REPO_DIR" --mode=archive

	# a flatpak bundle is an ostree static delta, so import it with ostree alone
	docmd ostree static-delta apply-offline --repo="$FLATPAK_REPO_DIR" "$flatpak_file" \
		|| { rm -rf "$FLATPAK_REPO_DIR" ; fatal "failed to import flatpak bundle $flatpak_file" ; }

	# apply-offline imports the objects but creates no ref; take the commit checksum
	FLATPAK_REF=$(find "$FLATPAK_REPO_DIR/objects" -name '*.commit' | head -n1 \
		| sed 's|.*/objects/||; s|/||; s|\.commit$||')
	[ -n "$FLATPAK_REF" ] || { rm -rf "$FLATPAK_REPO_DIR" ; fatal "could not get commit from flatpak repository" ; }
}

# Extract flatpak bundle via a temporary OSTree repo
extract_flatpak()
{
	local arc="$1"
	local subdir="$2"

	flatpak_prepare_repo "$arc" "extract"

	local checkout_root
	checkout_root=$(mktemp -d "$(pwd)/UXXXXXXXX")
	docmd ostree checkout --repo="$FLATPAK_REPO_DIR" --user-mode "$FLATPAK_REF" "$checkout_root/payload"

	mkdir -p "$subdir"
	# the app payload lives in files/; fall back to the whole tree otherwise
	if [ -d "$checkout_root/payload/files" ] ; then
		docmd cp -a "$checkout_root/payload/files/." "$subdir/"
	else
		docmd cp -a "$checkout_root/payload/." "$subdir/"
	fi

	rm -rf "$checkout_root" "$FLATPAK_REPO_DIR"
}

# Extract the filesystem payload only, without running package scripts.
extract_deb()
{
	local arc="$1"
	local subdir="$2"
	if [ -n "$HAVE_7Z" ] ; then
		local listing member tdir ret
		# Some reduced 7-Zip builds cannot read ar/DEB archives.
		if listing=$(run_7z l -tAr -slt -ba "$arc" 2>/dev/null) ; then
			member=$(printf '%s\n' "$listing" | sed -n 's/^Path = //p' | grep -E '^data\.tar(\.(gz|xz|zst|bz2|lzma))?$')
			[ -n "$member" ] && [ "$(printf '%s\n' "$member" | wc -l)" = 1 ] \
				|| fatal "Can't find a unique supported data.tar member in $arc"
			tdir=$(mktemp -d "${TMPDIR:-/tmp}/erc-deb.XXXXXXXX") || return 1
			if run_7z x -tAr -so "$arc" "$member" > "$tdir/$member" ; then
				mkdir -p "$subdir" || { rm -rf "$tdir"; return 1; }
				# Use tar for the payload to preserve Unix permissions and links.
				if [ "$member" = data.tar ] ; then
					docmd tar -xpf "$tdir/$member" -C "$subdir"
				else
					( set -o pipefail; run_7z x -so "$tdir/$member" | tar -xp -C "$subdir" )
				fi
				ret=$?
			else
				ret=$?
			fi
			rm -rf "$tdir"
			return "$ret"
		fi
	fi
	if is_command dpkg-deb ; then
		docmd dpkg-deb --extract "$arc" "$subdir"
		return
	fi

	is_command ar || fatal "ar is required to extract DEB packages without dpkg-deb"
	local members member
	members=$(ar t "$arc") || return 1
	member=$(printf '%s\n' "$members" | grep -E '^data\.tar(\.(gz|xz|zst|bz2|lzma))?$')
	[ -n "$member" ] && [ "$(printf '%s\n' "$member" | wc -l)" = 1 ] \
		|| fatal "Can't find a unique supported data.tar member in $arc"
	local decomp
	case "$member" in
		*.gz) decomp="gzip -dc" ;;
		*.xz|*.lzma) decomp="xz -dc" ;;
		*.zst) decomp="zstd -dc" ;;
		*.bz2) decomp="bzip2 -dc" ;;
		*.tar) decomp="cat" ;;
	esac
	mkdir -p "$subdir" || return 1
	# Propagate ar and decompressor errors, including a truncated stream.
	( set -o pipefail; ar p "$arc" "$member" | $decomp | tar -xp -C "$subdir" )
}

# TODO: move to patool
# Extract special archive types that are not supported by patool
extract_special_archive()
{
	local arc="$1"
	local type="$2"
	local orig_dir="$PWD"
	local subdir
	local use_tdir=""
	if [ -n "$here" ] || [ -n "$flat" ] ; then
		subdir="${extract_dir:-.}"
	elif [ -n "$extract_dir" ] ; then
		subdir=$(mktemp -d "$(dirname "$extract_dir")/UXXXXXXXX")
		use_tdir=1
	else
		subdir=$(mktemp -d "$(pwd)/UXXXXXXXX")
		use_tdir=1
	fi

	local flat_tdir
	if [ -n "$flat" ] ; then
		flat_tdir=$(mktemp -d "$(realpath "$subdir")/UXXXXXXXX")
		subdir="$flat_tdir"
	fi

	case "$type" in
		deb)
			extract_deb "$arc" "$subdir" || fatal "Could not extract DEB package $arc"
			;;
		exe|dll)
			extract_7z_to_subdir "$arc" "$subdir"
			;;
		run)
			if is_qtifw_installer "$arc" ; then
				extract_qtifw "$arc" "$subdir"
			else
				extract_makeself "$arc" "$subdir"
			fi
			;;
		AppImage|appimage)
			extract_appimage "$arc" "$subdir"
			;;
		squashfs|snap)
			extract_squashfs_image "$arc" "$subdir"
			;;
		flatpak)
			extract_flatpak "$arc" "$subdir"
			;;
		*)
			[ -n "$use_tdir" ] && rmdir "$subdir"
			return 1
			;;
	esac
	cd "$orig_dir"

	if [ -n "$flat_tdir" ] ; then
		local target_dir="${extract_dir:-$orig_dir}"
		find "$flat_tdir" -type f -exec mv -t "$target_dir" -- {} +
		rm -rf "$flat_tdir"
	elif [ -n "$use_tdir" ] ; then
		if [ -n "$extract_dir" ] ; then
			move_to_target_dir "$subdir" "$extract_dir"
		else
			local target_name="$(get_archive_name "$arc")"
			if [ -d "$target_name" ] ; then
				move_to_target_dir "$subdir" "$target_name"
			else
				move_from_tdir "$subdir" "$target_name"
			fi
		fi
	fi

	exit
}

extract_by_type()
{
	local arc="$1"
	local type="$2"
	shift 2

	# TODO: check if there is only one file?
	# use subdir if there is no subdir in archive
	case "$type" in
		tar.gz|tgz)
			if is_command gzip ; then
				extract_command "tar -xhzf" "$arc"
			elif [ -n "$HAVE_7Z" ] ; then
				extract_7z_stream "$arc"
			else
				fatal "Could not find gzip package. Please install gzip package and retry."
			fi
			;;
		tar.xz|txz|tar.lzma)
			if is_command xz ; then
				extract_command "tar -xhJf" "$arc"
			elif [ -n "$HAVE_7Z" ] ; then
				extract_7z_stream "$arc"
			else
				fatal "Could not find xz package. Please install xz package and retry."
			fi
			;;
		tar.zst)
			if is_command zstd ; then
				extract_command "tar -I zstd -xhf" "$arc"
			elif [ -n "$HAVE_7Z" ] ; then
				extract_7z_stream "$arc"
			else
				fatal "Could not find zstd package. Please install zstd package and retry."
			fi
			;;
		tar.bz2|tbz2)
			if is_command bunzip2 ; then
				extract_command "tar -xhjf" "$arc"
			elif [ -n "$HAVE_7Z" ] ; then
				extract_7z_stream "$arc"
			else
				fatal "Could not find bzip2 package. Please install bzip2 package and retry."
			fi
			;;
		tar)
			extract_command "tar -xhf" "$arc"
			;;
		*)
			run_7z x -y "$arc" "$@"
			#fatal "Not yet supported extracting of $type archives"
			;;
	esac
}

is_system_dir()
{
	case "$1" in
		opt|usr|etc|var|bin|sbin|lib|lib64|home|root|srv|tmp|run|mnt|media|boot|dev|proc|sys)
			return 0 ;;
	esac
	return 1
}

# Move extracted contents from temp dir to existing target directory (-C)
# Single non-system directory is unwrapped (contents moved directly into target)
move_to_target_dir()
{
	local tdir="$1"
	local target="$2"

	shopt -s nullglob dotglob
	local items=("$tdir"/*)
	shopt -u nullglob dotglob

	if [ ${#items[@]} -eq 1 ] && [ -d "${items[0]}" ] ; then
		if is_system_dir "$(basename "${items[0]}")" ; then
			mv -- "${items[0]}" "$target/"
		else
			# single directory: move its contents into target
			shopt -s dotglob
			mv -- "${items[0]}"/* "$target/"
			shopt -u dotglob
			rmdir -- "${items[0]}"
		fi
	else
		mv -- "${items[@]}" "$target/"
	fi
	rmdir "$tdir"
}

# Move extracted contents from temp dir to current directory (normal extraction)
# Single directory is renamed to subdir, single file goes to current dir
move_from_tdir()
{
	local tdir="$1"
	local subdir="$2"

	shopt -s nullglob dotglob
	local items=("$tdir"/*)
	shopt -u nullglob dotglob

	if [ ${#items[@]} -eq 1 ] && [ -e "${items[0]}" ] ; then
		if [ -d "${items[0]}" ] ; then
			if is_system_dir "$(basename "${items[0]}")" ; then
				mkdir -p "$subdir"
				mv -- "${items[0]}" "$subdir/"
			else
				mv -- "${items[0]}" "$subdir"
			fi
		else
			mv -- "${items[0]}" .
		fi
		rmdir "$tdir"
	else
		mv -- "$tdir" "$subdir"
	fi
}

extract_archive()
{
	local arc="$1"
	shift

	local type="$(get_archive_type "$arc")"
	[ -n "$type" ] || fatal "Can't recognize type of $arc."

	arc="$(realpath -s "$arc")"

	extract_special_archive "$arc" "$type"

	# --here: extract directly to target directory without subdir logic
	local target_dir="${extract_dir}"
	[ -n "$here" ] && [ -z "$target_dir" ] && target_dir="."

	if [ -n "$here" ] && [ -n "$target_dir" ] && [ -z "$flat" ] ; then
		if have_patool ; then
			docmd patool $verbose extract --outdir "$target_dir" "$arc"
		else
			cd "$target_dir" || fatal
			extract_by_type "$arc" "$type" "$@"
		fi
		return
	fi

	# -C: extract to temp dir, apply subdir logic, move to target
	if [ -n "$extract_dir" ] && [ -z "$here" ] && [ -z "$flat" ] ; then
		tdir=$(mktemp -d "$(dirname "$extract_dir")/UXXXXXXXX")
		local res
		if have_patool ; then
			docmd patool $verbose extract --outdir "$tdir" "$arc" "$@"
			res=$?
		else
			cd "$tdir" || fatal
			extract_by_type "$arc" "$type" "$@"
			res=$?
			cd - >/dev/null
		fi
		if [ "$res" -eq 0 ] ; then
			move_to_target_dir "$tdir" "$extract_dir"
		else
			rm -rf "$tdir"
		fi
		return $res
	fi

	tdir=$(mktemp -d "$(pwd)/UXXXXXXXX")
	local res
	if have_patool ; then
		docmd patool $verbose extract --outdir "$tdir" "$arc" "$@"
		res=$?
	else
		cd "$tdir" || fatal
		extract_by_type "$arc" "$type" "$@"
		res=$?
		cd - >/dev/null
	fi

	if [ "$res" -eq 0 ] ; then
		if [ -n "$flat" ] ; then
			# --flat: move all files to target, stripping directory structure
			local dest="${target_dir:-.}"
			find "$tdir" -type f -exec mv -t "$dest" -- {} +
			rm -rf "$tdir"
		else
			local target_name="$(get_archive_name "$arc")"
			if [ -d "$target_name" ] ; then
				move_to_target_dir "$tdir" "$target_name"
			else
				move_from_tdir "$tdir" "$target_name"
			fi
		fi
	fi

	return $res
}

list_archive()
{
	local arc="$1"
	shift

	# TODO: move to patool
	if [ "$(get_archive_type "$arc" 2>/dev/null)" = "exe" ] ; then
		run_7z l "$arc" || fatal
		return
	fi

	if [ "$(get_archive_type "$arc" 2>/dev/null)" = "flatpak" ] ; then
		flatpak_prepare_repo "$(realpath -s "$arc")" "list"
		docmd ostree ls --repo="$FLATPAK_REPO_DIR" -R "$FLATPAK_REF"
		rm -rf "$FLATPAK_REPO_DIR"
		return
	fi

	if have_patool ; then
		docmd patool $verbose list "$arc" "$@"
		return
	fi

	local type="$(get_archive_type "$arc")"
	case "$type" in
		*)
			run_7z l "$arc" "$@"
			#fatal "Not yet supported listing of $type archives"
			;;
	esac

}

test_archive()
{
	local arc="$1"
	shift

	# TODO: move to patool
	if [ "$(get_archive_type "$arc" 2>/dev/null)" = "exe" ] ; then
		run_7z t "$arc" || fatal
		return
	fi

	if [ "$(get_archive_type "$arc" 2>/dev/null)" = "flatpak" ] ; then
		flatpak_prepare_repo "$(realpath -s "$arc")" "test"
		rm -rf "$FLATPAK_REPO_DIR"
		echo "Flatpak file is valid"
		return
	fi

	if have_patool ; then
		docmd patool $verbose test "$arc" "$@"
		return
	fi

	local type="$(get_archive_type "$arc")"
	case "$type" in
		*)
			run_7z t "$arc" "$@"
			#fatal "Not yet supported test of $type archives"
			;;
	esac

}

__repack_via_tmp()
{
	sfile="$(realpath -s "$1")"
	dfile="$(realpath -s "$2")"
	ddir="$(dirname "$dfile")"
	tdir="$(mktemp -d "$ddir/UXXXXXXXX")" && cd "$tdir" || fatal
	trap 'rm -fr "$tdir"' EXIT
	extract_archive "$sfile" || fatal
	create_archive "$dfile" "."
	#cd - >/dev/null
	#rm -fr "$tdir"
}

# Repack special archive types that are not supported by patool
repack_special_archive()
{
	local ftype="$(get_archive_type "$1")"
	case "$ftype" in
		run)
			if is_qtifw_installer "$1" ; then
				__repack_via_tmp "$1" "$2"
				exit
			fi
			# makeself payload is already tar, just decompress
			extract_makeself_tar "$1" > "$2"
			exit
			;;
		exe|dll|AppImage|appimage|squashfs|snap)
			__repack_via_tmp "$1" "$2"
			exit
			;;
	esac
}

repack_archive()
{
	repack_special_archive "$1" "$2"

	if have_patool ; then
		docmd patool $verbose repack "$1" "$2"
		return
	fi

	# TODO: if both have tar, try unpack | pack

	local ftype="$(get_archive_type "$1")"
	local ttype="$(get_archive_type "$2")"
	case "$ftype-$ttype" in
		tar.*-tar|tgz-tar)
			run_7z x -so "$1" > "$2"
			;;
		tar-tar.*)
			run_7z a -si "$2" < "$1"
			;;
		tar.*-tar.*)
			run_7z x -so "$1" | run_7z a -si "$2"
			;;
		*)
			__repack_via_tmp "$1" "$2"
			;;
	esac

}


phelp()
{
	echo "$Descr
$Usage
 Commands:
$(get_help HELPCMD)

 Options:
$(get_help HELPOPT)

 Extraction rules:
    Single file in archive     -> extracted to current directory
    Single directory in archive -> renamed to BASENAME/
    System dir (opt, usr, etc) -> wrapped in BASENAME/ (not renamed)
    Multiple files or dirs     -> extracted to BASENAME/ subdirectory
    Use --here to skip creating subdirectory, --flat to strip all paths

 Examples:
    # erc dir - pack dir to dirname.zip
    # erc a archive.zip file(s)... - pack files to archive.zip
    # erc [x] archive.zip - unpack
    # unerc archive.zip - unpack
    # erc [repack] archive1.zip... archive2.rar 7z: - repack all to 7z
    # erc -f [repack] archive.zip archive.7z - force repack zip to 7z (override target in anyway)
    # erc -C dir archive.zip - extract archive directly to dir
    # erc --here archive.zip - extract as-is without creating subdirectory
    # erc --flat archive.zip - extract all files stripping directory structure
    # erc file/dir zip: - pack file to zip
    # erc basename archive.tar.gz - print predicted directory name (archive)
"
}

print_version()
{
        echo "Etersoft archive manager version @VERSION@"
        echo "Copyright (c) Etersoft 2013-2026"
        echo "This program may be freely redistributed under the terms of the GNU AGPLv3."
}

progname="${0##*/}"

Usage="Usage: $progname [options] [<command>] [params]..."
Descr="erc - universal archive manager"


force=
target=
extract_dir=
verbose=--verbose
quiet=
use_7z=
use_patool=
here=
flat=

if [ -z "$*" ] ; then
    echo "Etersoft archive manager version @VERSION@" >&2
    echo "Run $0 --help to get help" >&2
    exit 1
fi

while [ -n "$1" ] ; do
case "$1" in
    -h|--help|help)       # HELPOPT: this help
        phelp
        return
        ;;
    -V|--version)         # HELPOPT: print version
        print_version
        return
        ;;
    -q|--quiet)           # HELPOPT: be silent
        verbose=
        quiet=1
        ;;
    -f|--force)           # HELPOPT: override target
        force=-f
        ;;
    --use-patool)         # HELPOPT: force use patool as backend
        use_patool=1
        ;;
    --use-7z)             # HELPOPT: force use 7z as backend
        use_7z=1
        ;;
    --here|--no-subdir)   # HELPOPT: extract to current directory without creating a subdirectory
        here=1
        ;;
    -j|--flat|--junk-paths)  # HELPOPT: extract all files without directory structure
        flat=1
        ;;
    -C)                   # HELPOPT: extract to specified directory
        shift
        extract_dir="$1"
        ;;
    --directory|--extract-to|--destination|--outdir)
        shift
        extract_dir="$1"
        ;;
    --directory=*|--extract-to=*|--destination=*|--outdir=*)
        extract_dir="${1#*=}"
        ;;
    -a|-e|-x|-u|-l|-t|-b)
        # these are commands, not options
        break
        ;;
    -*)
        fatal "Unknown option '$1'"
        ;;
    *)
        break
        ;;
esac
shift
done

set_backend

cmd="$1"

lastarg="${@: -1}"

# Just printout help if run without args
if [ -z "$cmd" ] ; then
    print_version
    echo
    fatal "Run $ $progname --help for get help"
fi



# if the first arg is some archive, suggest extract
if get_archive_type "$cmd" 2>/dev/null >/dev/null ; then
    if is_target_format $lastarg ; then
        cmd=repack
    else
        cmd=extract
    fi
# erc dir (pack to zip by default)
elif [ -d "$cmd" ] && [ -z "$2" ] ; then
    cmd=pack
    target=$(basename "$1").zip
# erc dir zip:
elif test -r "$1" && is_target_format "$2" ; then
    cmd=pack
elif [ "$progname" = "unerc" ] ; then
    cmd=extract
else
    shift
fi


# TODO: Если программа-архиватор не установлена, предлагать установку с помощью epm

case $cmd in
    a|-a|create|pack|add)        # HELPCMD: create archive / add file(s) to archive
        # TODO: realize archive addition if already exist (and separate adding?)
        if [ -z "$target" ] && is_target_format $lastarg ; then
            [ $# = 2 ] || fatal "Need two args"
            target="$(build_target_name "$1" "$2")"
            # clear last arg
            set -- "${@:1:$(($#-1))}"
        fi
        [ -z "$target" ] && target="$1" && shift

        if [ -e "$target" ] ; then
            [ -n "$force" ] || fatal "Target $target already exists. Use -f to overwrite."
            docmd rm -f "$target"
        fi
        create_archive "$target" "$@"
        ;;
    e|x|-e|-x|u|-u|extract|unpack)          # HELPCMD: extract files from archive
        if [ -n "$extract_dir" ] ; then
            mkdir -p "$extract_dir" || fatal "Can't create directory '$extract_dir'"
            extract_dir="$(realpath -s "$extract_dir")"
        fi
        extract_archive "$@"
        ;;
# TODO: implement deletion
#    d|delete)             # HELPCMD: delete file(s) from archive
#        docmd patool delete "$@"
#        ;;
    l|-l|list)               # HELPCMD: list archive contents
        list_archive "$@"
        ;;
    t|-t|test|check)         # HELPCMD: test for archive integrity
        test_archive "$@"
        ;;
    type)                 # HELPCMD: print type of archive
        get_archive_type "$1" || fatal "Can't recognize $1 as archive"
        ;;
    basename)             # HELPCMD: print the predicted directory name for the archive
        get_archive_name "$1" || fatal "Can't recognize $1 as archive"
        ;;
    diff)                 # HELPCMD: compare two archive
        # check 2 arg
        docmd patool $verbose diff "$@"
        ;;
    b|-b|bench|benchmark)    # HELPCMD: do CPU benchmark
        #assure_cmd $HAVE_7Z
        # TODO: can be $HAVE_7Za?
        run_7z b
        ;;
    search|grep)               # HELPCMD: search in files from archive
        docmd patool $verbose search "$@"
        ;;
    repack|conv)          # HELPCMD: convert source archive to target
        # TODO: need repack remove source file?
        # TODO: check for 2 arg
        if ! is_target_format $lastarg ; then
            [ $# = 2 ] || fatal "Need two args"
            [ "$(realpath "$1")" = "$(realpath "$2")" ] && warning "Output file is the same as input" && return
            [ -e "$2" ] && [ -n "$force" ] && docmd rm -f "$2"
            repack_archive "$1" "$2"
            return
        fi

        # add support for target like zip:
        for i in "$@" ; do
            [ "$i" = "$lastarg" ] && continue
            target="$(build_target_name "$i" "$lastarg")"
            [ "$(realpath "$i")" = "$(realpath "$target")" ] && warning "Output file is the same as input" && return
            [ -e "$target" ] && [ -n "$force" ] && docmd rm -f "$target"
            repack_archive "$i" "$target" || return
        done

        ;;
    formats)              # HELPCMD: lists supported archive formats
        # TODO: print allowed with current programs separately
        if [ -n "$verbose" ] && have_patool ; then
            docmd patool formats "$@"
            echo "Also we supports:"
            ( list_subformats ; list_extraformats ) | sed -e "s|^|  |"
        else
            list_formats
        fi
        ;;
    *)
        # TODO: If we have archive in parameter, just unpack it
        fatal "Unknown command $1"
        ;;
esac
}
################# end of incorporated bin/tools_erc #################


################# incorporate bin/tools_ercat #################
internal_tools_ercat()
{
#!/bin/bash
#
# Copyright (C) 2013, 2020, 2023, 2026  Etersoft
# Copyright (C) 2013, 2020, 2023, 2026  Vitaly Lipatov <lav@etersoft.ru>
#
# This program is free software: you can redistribute it and/or modify
# it under the terms of the GNU Affero General Public License as published by
# the Free Software Foundation, either version 3 of the License, or
# (at your option) any later version.
#
# This program is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
# GNU Affero General Public License for more details.
#
# You should have received a copy of the GNU Affero General Public License
# along with this program. If not, see <http://www.gnu.org/licenses/>.
#

PROGDIR=$(dirname "$0")
[ "$PROGDIR" = "." ] && PROGDIR=$(pwd)

# will replaced to /usr/share/erc during install
SHAREDIR=$(dirname "$0")

load_helper()
{
    local CMD="$SHAREDIR/$1"
    [ -r "$CMD" ] || fatal "Have no $CMD helper file"
    . "$CMD"
}

load_helper erc-sh-functions
load_helper erc-sh-archive

check_tty

phelp()
{
	echo "$Descr
$Usage
 Commands:
$(get_help HELPCMD)

 Options:
$(get_help HELPOPT)
"
}

print_version()
{
        echo "Etersoft uncompressor version @VERSION@"
        echo "Copyright (c) Etersoft 2013, 2020, 2023, 2026"
        echo "This program may be freely redistributed under the terms of the GNU AGPLv3."
}

# Run decompressor on $file (from caller scope) or stdin
decomp()
{
    local prg="$1"
    local pkg="$2"
    shift 2
    if ! is_command "$prg" ; then
        epm assure "$prg" "$pkg" || fatal "Try install $pkg package for $prg unpack command."
    fi
    if [ -n "$file" ] ; then
        docmd "$prg" "$@" "$file" || fatal
    else
        docmd "$prg" "$@" || fatal
    fi
}

# Decompress to stdout
# Usage: unpack_type TYPE [FILE]
# Without FILE, reads from stdin
unpack_type()
{
    local file="$2"
    case $1 in
        gz|gzip)
            if is_command pigz ; then
                decomp pigz pigz -dc
            else
                decomp gunzip gzip -c
            fi
            ;;
        bz2|bzip2)
            if is_command pbzip2 ; then
                decomp pbzip2 pbzip2 -dc
            else
                decomp bzcat bzip2
            fi
            ;;
        xz)
            if [ -n "$file" ] && is_command pixz ; then
                docmd pixz -d < "$file"
            else
                decomp xzcat xz
            fi
            ;;
        Z|compress)
            decomp zcat gzip
            ;;
        lzma)
            decomp lzcat xz
            ;;
        zst|zstd)
            decomp zstdcat zstd
            ;;
        lz4)
            decomp lz4 lz4 -dc
            ;;
        plain)
            if [ -n "$file" ] ; then
                docmd cat "$file" || fatal
            else
                cat
            fi
            ;;
        *)
            fatal "Unsupported compression format $1"
            ;;
    esac
}

# Read from stdin, detect format via file(1), decompress to stdout
process_stdin()
{
    local hex mime TYPE

    # Read first 14 bytes as hex (enough for file(1) to detect all formats)
    hex=$(dd bs=1 count=14 2>/dev/null | bytes_to_hex)

    if [ -z "$hex" ] ; then
        return 0
    fi

    mime=$(hex_to_bytes "$hex" | file --mime-type -b -)

    if TYPE=$(mime_to_type "$mime") ; then
        { hex_to_bytes "$hex"; cat; } | unpack_type "$TYPE"
    else
        fatal "Unknown binary data on stdin ($mime), cannot detect compression format"
    fi
}

progname="${0##*/}"

Usage="Usage: $progname [options] [file(s)...|-]"
Descr="ercat - universal file uncompressor (supports stdin)"

quiet=
cmd=$1

# No args: read from stdin if piped, otherwise show help
if [ -z "$cmd" ] ; then
    if [ -t 0 ] ; then
        print_version
        echo
        fatal "Run $ $progname --help for get help"
    else
        process_stdin
         return $?
    fi
fi

case $cmd in
    -h|--help|help)       # HELPOPT: this help
        phelp
        return
        ;;
    -q|--quiet)           # HELPOPT: be silent
        quiet=--quiet
        shift
        cmd=$1
        ;;
    -v|--version)         # HELPOPT: print version
        print_version
        return
        ;;
esac

rc=0
for f in "$@" ; do
    if [ "$f" = "-" ] ; then
        process_stdin || fatal
        continue
    fi
    TYPE=$(get_archive_ext "$f") || TYPE=$(detect_by_content "$f") || { warning "Skipping unrecognized $f" ; rc=1 ; continue ; }
    ( unpack_type "$TYPE" "$f" ) || { warning "Failed to unpack $f, skipping..." ; rc=1 ; }
done
 return $rc
}
################# end of incorporated bin/tools_ercat #################


################# incorporate bin/tools_estrlist #################
internal_tools_estrlist()
{
#!/bin/bash
# 2009-2010, 2012, 2017, 2020 Etersoft www.etersoft.ru
# Author: Vitaly Lipatov <lav@etersoft.ru>
# Public domain

# TODO: rewrite with shell commands, perl or C
# Python - http://www.linuxtopia.org/online_books/programming_books/python_programming/python_ch16s03.html
# Shell  - http://linux.byexamples.com/archives/127/uniq-and-basic-set-theory/
#        - http://maiaco.com/articles/shellSetOperations.php
# Perl   - http://docstore.mik.ua/orelly/perl/cookbook/ch04_09.htm
#        - http://blogs.perl.org/users/polettix/2012/03/sets-operations.html
# http://rosettacode.org/wiki/Symmetric_difference
# TODO: add unit tests
# http://ru.wikipedia.org/wiki/Операции_над_множествами

# Base set operations:
# * union
#   "1 2 3" "3 4 5" -> "1 2 3 4 5"
# * intersection
#   "1 2 3" "3 4 5" -> "3"
# * relative complement (substracted, difference) ( A ? B – members in A but not in B )
# http://en.wikipedia.org/wiki/Complement_%28set_theory%29
#   "1 3" "1 2 3 4" -> "2 4"
# * symmetric difference (симметричная разность) ( A ^ B – members in A or B but not both )
# http://en.wikipedia.org/wiki/Symmetric_difference
#   "1 2 3" "3 4 5" -> "1 2 4 5"

fatal()
{
        echo "FATAL: $*" >&2
        exit 1
}

strip()
{
        set -f
        set -- $@
        echo "$*"
        set +f
}

# legacy
strip_spaces()
{
        strip "$@"
}

# deprecated: use 'strip' instead
# legacy, line-by-line processing
filter_strip_spaces()
{
        local line
        while read -r line ; do
                strip "$line"
        done
}

is_empty()
{
        [ "$(strip "$*")" = "" ]
}

isempty()
{
        is_empty "$@"
}

first()
{
        set -f
        set -- $@
        echo "$1"
        set +f
}

last()
{
        local i last
        set -f
        for i in $@ ; do
                last="$i"
        done
        set +f
        echo "$last"
}

firstupper()
{
    # FIXME: works with GNU sed only
    list "$*" | sed 's/.*/\u&/'
}

tolower()
{
    # tr is broken in busybox (checked with OpenWrt)
    #echo "$*" | tr "[:upper:]" "[:lower:]"
    list "$*" | awk '{print tolower($0)}'
}


has_space()
{
        local res
        set -f
        set -- $@
        [ $# -gt 1 ]; res=$?
        set +f
        return $res
}

list()
{
        local i
        set -f
        for i in $@ ; do
                echo "$i"
        done
        set +f
}

count()
{
        set -f
        set -- $@
        echo $#
        set +f
}

union()
{
        set -f
        strip $(list $@ | sort -u)
        set +f
}

intersection()
{
        local RES=""
        local i j
        set -f
        for i in $2 ; do
            for j in $1 ; do
                [ "$i" = "$j" ] && RES="$RES $i"
            done
        done
        set +f
        strip "$RES"
}

uniq()
{
        union $@
}

has()
{
	local wd="$1"
	shift
	echo "$*" | grep -q -- "$wd"
}

# Note: used egrep! write '[0-9]+(first|two)', not '[0-9]\+...'
match()
{
	local wd="$1"
	shift
	echo "$*" | grep -E -q -- "$wd"
}


# remove_from_list "1." "11 12 21 22" -> "21 22"
reg_remove()
{
        local i
        local RES=
        set -f
        for i in $2 ; do
                echo "$i" | grep -q "^$1$" || RES="$RES $i"
        done
        set +f
        strip "$RES"
}

# remove_from_list "1." "11 12 21 22" -> "21 22"
reg_wordremove()
{
        local i
        local RES=""
        set -f
        for i in $2 ; do
                echo "$i" | grep -q -w "$1" || RES="$RES $i"
        done
        set +f
        strip "$RES"
}

reg_rqremove()
{
        local i
        local RES=""
        set -f
        for i in $2 ; do
                [ "$i" = "$1" ] || RES="$RES $i"
        done
        set +f
        strip "$RES"
}

# Args: LIST1 LIST2
# do_exclude_list print LIST2 list exclude fields contains also in LIST1
# Example: exclude "1 3" "1 2 3 4" -> "2 4"
exclude()
{
        local i
        local RES="$2"
        set -f
        for i in $1 ; do
                RES="$(reg_rqremove "$i" "$RES")"
        done
        set +f
        strip "$RES"
}

# regexclude_list "22 1." "11 12 21 22" -> "21"
reg_exclude()
{
        set -f
        # Each pattern as separate line with ^...$ anchors (BRE, not ERE)
        strip "$(list $2 | grep -vf <(list $1 | sed 's/.*/^&$/') | tr '\n' ' ')"
        set +f
}

# regexclude_list "22 1." "11 12 21 22" -> "21"
reg_wordexclude()
{
        set -f
        # Each pattern as separate line for grep -f (BRE, not ERE)
        strip "$(list $2 | grep -vwf <(list $1) | tr '\n' ' ')"
        set +f
}

# internal function
if_contain()
{
        local i
        for i in $2 ; do
            [ "$i" = "$1" ] && return
        done
        return 1
}

difference()
{
        local RES=""
        local i
        set -f
        for i in $1 ; do
            if_contain $i "$2" || RES="$RES $i"
        done
        for i in $2 ; do
            if_contain $i "$1" || RES="$RES $i"
        done
        set +f
        strip "$RES"
}


# reg_include "1." "11 12 21 22" -> "11 12"
reg_include()
{
        set -f
        # Each pattern as separate line with ^...$ anchors (BRE, not ERE)
        strip "$(list $2 | grep -f <(list $1 | sed 's/.*/^&$/') | tr '\n' ' ')"
        set +f
}

# reg_wordinclude "1." "11 12 21 22" -> "11 12"
reg_wordinclude()
{
        set -f
        # Each pattern as separate line for grep -f (BRE, not ERE)
        strip "$(list $2 | grep -wf <(list $1) | tr '\n' ' ')"
        set +f
}

contains()
{
    local word item found
    set -f
    for word in $1 ; do
        found=0
        for item in $2 ; do
            [ "$item" = "$word" ] && found=1 && break
        done
        [ "$found" = 0 ] && set +f && return 1
    done
    set +f
    return 0
}

example()
{
        local CMD="$1"
        local ARG1="$2"
        shift 2
        echo "\$ $0 $CMD \"$ARG1\" \"$@\""
        $0 $CMD "$ARG1" "$@"
}

example_res()
{
	example "$@" && echo TRUE || echo FALSE
}

help()
{
        echo "estrlist developed for string list operations. See also cut, join, paste..."
        echo "Usage: $0 <command> [args]"
        echo "Commands:"
        echo "  strip [args]                      - remove extra spaces"
#        echo "  reg_remove  <PATTERN> [word list] - remove words containing a match to the given PATTERN (grep notation)"
#        echo "  reg_wordremove  <PATTERN> [word list] - remove words containing a match to the given PATTERN (grep -w notation)"
        echo "  exclude <list1> <list2>           - print list2 items exclude list1 items"
        echo "  reg_exclude <list PATTERN> [word list] - print only words that do not match PATTERN"
        echo "  reg_wordexclude <list PATTERN> [word list] - print only words that do not match PATTERN (word boundary)"
        echo "  reg_include <list PATTERN> [word list] - print only words that match PATTERN"
        echo "  reg_wordinclude <list PATTERN> [word list] - print only words that match PATTERN (word boundary)"
        echo "  has <PATTERN> string              - check the string for a match to the regular expression given in PATTERN (grep notation)"
        echo "  match <PATTERN> string            - check the string for a match to the regular expression given in PATTERN (egrep notation)"
        echo "  isempty [string] (is_empty)       - true if string has no any symbols (only zero or more spaces)"
        echo "  has_space [string]                - true if string has whitespace (space, tab, newline)"
        echo "  union [word list]                 - sort and remove duplicates"
        echo "  intersection <list1> <list2>      - print only intersected items (the same in both lists)"
        echo "  difference <list1> <list2>        - symmetric difference between lists items (not in both lists)"
        echo "  uniq [word list]                  - alias for union"
        echo "  list [word list]                  - just list words line by line"
        echo "  count [word list]                 - print word count"
        echo "  contains <word> [word list]       - check if word list contains the word"
        echo "  first <word list>                 - print first word"
        echo "  last <word list>                  - print last word"
        echo "  firstupper <word list>            - print the words with first letter of each in upper case"
        echo "  tolower <word list>               - print the words in lower case"
        echo
        echo "Legacy:"
        echo "  strip_spaces                      - alias for strip"
        echo
        echo "Examples:"
        example strip "  hello   world  "
        echo "echo '  hello   world  ' | \$0 strip -"
#        example reg_remove "1." "11 12 21 22"
#        example reg_wordremove "1." "11 12 21 22"
        example exclude "1 3" "1 2 3 4"
        example reg_exclude "22 1." "11 12 21 22"
        example reg_wordexclude "wo.* er" "work were more else"
        example reg_include "1." "11 12 21 22"
        example reg_wordinclude "lib" "lib libfoo foolib"
        example reg_wordinclude "lib.*" "lib-foo libbar other"
        example union "1 2 2 3 3"
        example_res contains "wo" "wo wor"
        example_res contains "word" "wo wor"
        example count "1 2 3 4 10"
        example_res isempty "  "
        #example_res isempty " 1 "
        example_res has ex "exactly"
        example_res has exo "exactly"
        example_res match "M[0-9]+" "M250"
        example_res match "M[0-9]+" "MI"
        example_res first "1 2 3"
        example_res last "1 2 3"
        example_res firstupper "world camp"
        example_res tolower "World Camp"
}

COMMAND="$1"
if [ -z "$COMMAND" ] ; then
        echo "Run with --help for get command description." >&2
        exit 1
fi

if [ "$COMMAND" = "-h" ] || [ "$COMMAND" = "--help" ] ; then
        COMMAND="help"
fi

# command aliases
case "$COMMAND" in
    reg_remove|reg_wordremove)
        fatal "obsoleted command $COMMAND"
        ;;
esac

shift

# FIXME: do to call function directly, use case instead?
if [ "$COMMAND" = "--" ] ; then
    # ignore all options (-)
    COMMAND="$1"
    shift
    "$COMMAND" "$@"
elif [ "$1" = "-" ] ; then
    shift
    "$COMMAND" "$(cat) $@"
elif [ "$2" = "-" ] ; then
    "$COMMAND" "$1" "$(cat)"
else
    "$COMMAND" "$@"
fi
}
################# end of incorporated bin/tools_estrlist #################


################# incorporate bin/tools_json #################
internal_tools_json()
{

# License: MIT or Apache
# Homepage: http://github.com/dominictarr/JSON.sh

throw() {
  echo "$*" >&2
  exit 1
}

BRIEF=0
LEAFONLY=0
PRUNE=0
NO_HEAD=0
NORMALIZE_SOLIDUS=0

usage() {
  echo
  echo "Usage: JSON.sh [-b] [-l] [-p] [-s] [-h]"
  echo
  echo "-p - Prune empty. Exclude fields with empty values."
  echo "-l - Leaf only. Only show leaf nodes, which stops data duplication."
  echo "-b - Brief. Combines 'Leaf only' and 'Prune empty' options."
  echo "-n - No-head. Do not show nodes that have no path (lines that start with [])."
  echo "-s - Remove escaping of the solidus symbol (straight slash)."
  echo "-h - This help text."
  echo
}


parse_options() {
  set -- "$@"
  local ARGN=$#
  while [ "$ARGN" -ne 0 ]
  do
    case $1 in
      -h) usage
          exit 0
      ;;
      -b) BRIEF=1
          LEAFONLY=1
          PRUNE=1
      ;;
      -l) LEAFONLY=1
      ;;
      -p) PRUNE=1
      ;;
      -n) NO_HEAD=1
      ;;
      -s) NORMALIZE_SOLIDUS=1
      ;;
      ?*) echo "ERROR: Unknown option."
          usage
          exit 0
      ;;
    esac
    shift 1
    ARGN=$((ARGN-1))
  done
}

# compatibility
awk_egrep () {
  local pattern_string=$1

  a='' gawk '{
    while ($0) {
      start=match($0, pattern);
      token=substr($0, start, RLENGTH);
      print token;
      $0=substr($0, start+RLENGTH);
    }
  }' pattern="$pattern_string"
}

tokenize () {
  local GREP
  local ESCAPE
  local CHAR

  if echo "test string" | grep -E -ao --color=never "test" >/dev/null 2>&1
  then
    GREP='grep -E -ao --color=never'
  else
    GREP='grep -E -ao'
  fi

  if echo "test string" | grep -E -o "test" >/dev/null 2>&1
  then
    ESCAPE='(\\[^u[:cntrl:]]|\\u[0-9a-fA-F]{4})'
    CHAR='[^[:cntrl:]"\\]'
  else
    GREP=awk_egrep
    ESCAPE='(\\\\[^u[:cntrl:]]|\\u[0-9a-fA-F]{4})'
    CHAR='[^[:cntrl:]"\\\\]'
  fi

  local STRING="\"$CHAR*($ESCAPE$CHAR*)*\""
  local NUMBER='-?(0|[1-9][0-9]*)([.][0-9]*)?([eE][+-]?[0-9]*)?'
  local KEYWORD='null|false|true'
  local SPACE='[[:space:]]+'

  # Force zsh to expand $A into multiple words
  local is_wordsplit_disabled=$(unsetopt 2>/dev/null | grep -c '^shwordsplit$')
  if [ $is_wordsplit_disabled != 0 ]; then setopt shwordsplit; fi
  $GREP "$STRING|$NUMBER|$KEYWORD|$SPACE|." | grep -E -v "^$SPACE$"
  if [ $is_wordsplit_disabled != 0 ]; then unsetopt shwordsplit; fi
}

parse_array () {
  local index=0
  local ary=''
  read -r token
  case "$token" in
    ']') ;;
    *)
      while :
      do
        parse_value "$1" "$index"
        index=$((index+1))
        ary="$ary""$value" 
        read -r token
        case "$token" in
          ']') break ;;
          ',') ary="$ary," ;;
          *) throw "EXPECTED , or ] GOT ${token:-EOF}" ;;
        esac
        read -r token
      done
      ;;
  esac
  [ "$BRIEF" -eq 0 ] && value=$(printf '[%s]' "$ary") || value=
  :
}

parse_object () {
  local key
  local obj=''
  read -r token
  case "$token" in
    '}') ;;
    *)
      while :
      do
        case "$token" in
          '"'*'"') key=$token ;;
          *) throw "EXPECTED string GOT ${token:-EOF}" ;;
        esac
        read -r token
        case "$token" in
          ':') ;;
          *) throw "EXPECTED : GOT ${token:-EOF}" ;;
        esac
        read -r token
        parse_value "$1" "$key"
        obj="$obj$key:$value"        
        read -r token
        case "$token" in
          '}') break ;;
          ',') obj="$obj," ;;
          *) throw "EXPECTED , or } GOT ${token:-EOF}" ;;
        esac
        read -r token
      done
    ;;
  esac
  [ "$BRIEF" -eq 0 ] && value=$(printf '{%s}' "$obj") || value=
  :
}

parse_value () {
  local jpath="${1:+$1,}$2" isleaf=0 isempty=0 print=0
  case "$token" in
    '{') parse_object "$jpath" ;;
    '[') parse_array  "$jpath" ;;
    # At this point, the only valid single-character tokens are digits.
    ''|[!0-9]) throw "EXPECTED value GOT ${token:-EOF}" ;;
    *) value=$token
       # if asked, replace solidus ("\/") in json strings with normalized value: "/"
       [ "$NORMALIZE_SOLIDUS" -eq 1 ] && value=$(echo "$value" | sed 's#\\/#/#g')
       isleaf=1
       [ "$value" = '""' ] && isempty=1
       ;;
  esac
  [ "$value" = '' ] && return
  [ "$NO_HEAD" -eq 1 ] && [ -z "$jpath" ] && return

  [ "$LEAFONLY" -eq 0 ] && [ "$PRUNE" -eq 0 ] && print=1
  [ "$LEAFONLY" -eq 1 ] && [ "$isleaf" -eq 1 ] && [ $PRUNE -eq 0 ] && print=1
  [ "$LEAFONLY" -eq 0 ] && [ "$PRUNE" -eq 1 ] && [ "$isempty" -eq 0 ] && print=1
  [ "$LEAFONLY" -eq 1 ] && [ "$isleaf" -eq 1 ] && \
    [ $PRUNE -eq 1 ] && [ $isempty -eq 0 ] && print=1
  [ "$print" -eq 1 ] && printf "[%s]\t%s\n" "$jpath" "$value"
  :
}

parse () {
  read -r token
  parse_value
  read -r token
  case "$token" in
    '') ;;
    *) throw "EXPECTED EOF GOT $token" ;;
  esac
}

if ([ "$0" = "$BASH_SOURCE" ] || ! [ -n "$BASH_SOURCE" ]);
then
  parse_options "$@"
  tokenize | parse
fi

# vi: expandtab sw=2 ts=2
}
################# end of incorporated bin/tools_json #################


epm_main()
{

eget_backend="$EGET_BACKEND"

# fast call for tool
if [ "$1" = "tool" ] ; then
        shift
        epm_tool "$@"
        exit
fi

if [ "$1" = "--inscript" ] && [ "$2" = "tool" ] ; then
        shift 2
        epm_tool "$@"
        exit
fi


set_pm_type

check_tty

#############################

phelp()
{
    echo "$Descr"
    echo "$Usage"
    echo ""
    message "Options:"
    get_help HELPOPT
    echo ""
    message "Short commands:"
    get_help HELPSHORT
    echo ""
    get_help HELPCMD
    echo ""
    message "Examples:
    $ epmi etckeeper      install etckeeper package
    $ epmqp lib           print out all installed packages with 'lib' in a name
    $ epmqf ip            print out a package the command 'ip' from is
"
}

print_version()
{
        local tg_link=$(make_osc8_link "https://t.me/useepm")
        local max_link=$(make_osc8_link "https://max.eepm.ru")
        local matrix_link=$(make_osc8_link "https://matrix.eepm.ru")
        local wiki_link=$(make_osc8_link "https://wiki.etersoft.ru/Epm")
        message 'EPM package manager version $EPMVERSION  Telegram: $tg_link  MAX: $max_link  Matrix: $matrix_link  $wiki_link
                 Running on $DISTRNAME/$DISTRVERSION ($PMTYPE package manager uses $PKGFORMAT package format)
                 Copyright (c) Etersoft 2012-2026
                 This program may be freely redistributed under the terms of the GNU AGPLv3.'
}


Usage=$(eval_gettext "Usage: epm [options] <command> [package name(s), package files]...") #"
Descr=$(eval_gettext "epm - EPM package manager")

debug=
verbose=$EPM_VERBOSE
quiet=
nodeps=
noremove=
allow_remove=
dryrun=
force=
full=
repack=
norepack=
install=
inscript=
scripts=
noscripts=
short=
direct=
sort=
non_interactive=$EPM_AUTO
download=
download_only=
parallel=
print_url=
interactive=
force_yes=
skip_installed=
skip_missed=
update_repo=
show_command_only=
manual_requires=
epm_cmd=
warmup=
pkg_files=
pkg_dirs=
pkg_names=
pkg_urls=
pkg_options=
quoted_args=
direct_args=
ipfs=
exclude=
force_overwrite=
norecommends=
regexp=

epm_vardir=/var/lib/eepm
epm_cachedir=/var/cache/eepm
eget_ipfs_db=$epm_vardir/eget-ipfs-db.txt

# load system wide config
for i in $CONFIGDIR/eepm.conf $CONFIGDIR/conf.d/*.conf ; do
    [ -f "$i" ] && . "$i"
done

# backend can be set in config (EPM_BACKEND), use it for nested epm calls too
if [ -n "$EPM_BACKEND" ] ; then
    export EPM_BACKEND
    set_pm_type
fi

# export eget settings if set in config
[ -n "$eget_backend" ] && export EGET_BACKEND="$eget_backend"
[ -n "$eget_options" ] && export EGET_OPTIONS="$eget_options"

# export proxy settings if set in config
# Note: apt may require /etc/apt/apt.conf.d/ config, see https://bugzilla.altlinux.org/38543
[ -n "$http_proxy" ] && export http_proxy
[ -n "$https_proxy" ] && export https_proxy
[ -n "$ftp_proxy" ] && export ftp_proxy
[ -n "$no_proxy" ] && export no_proxy

case $PROGNAME in
    epmi)                      # HELPSHORT: alias for epm install
        epm_cmd=install
        ;;
    epmI)                      # HELPSHORT: alias for epm Install
        epm_cmd=install
        update_repo="--update"
        ;;
    epme)                      # HELPSHORT: alias for epm remove
        epm_cmd=remove
        ;;
    epmcl)                     # HELPSHORT: alias for epm changelog
        epm_cmd=changelog
        ;;
    epmp)                      # HELPSHORT: alias for epm play
        epm_cmd=play
        direct_args=1
        ;;
    epmps)                     # HELPSHORT: alias for epm play --search
        epm_cmd=play
        quoted_args="--search"
        direct_args=1
        ;;
    epms)                      # HELPSHORT: alias for epm search
        epm_cmd=search
        direct_args=1
        ;;
    epmsf)                     # HELPSHORT: alias for epm search-file (epm sf)
        epm_cmd=search_file
        ;;
    epmwd)                     # HELPSHORT: alias for epm wd
        epm_cmd=whatdepends
        ;;
    epmq)                      # HELPSHORT: alias for epm query
        epm_cmd=query
        ;;
    epmqi)                     # HELPSHORT: alias for epm info
        epm_cmd=info
        ;;
    epmqf)                     # HELPSHORT: alias for epm belongs
        epm_cmd=query_file
        direct_args=1
        ;;
    epmqa)                     # HELPSHORT: alias for epm packages
        epm_cmd=packages
        direct_args=1
        ;;
    epmqp)                     # HELPSHORT: alias for epm qp (epm query package)
        epm_cmd=query_package
        direct_args=1
        ;;
    epmql)                     # HELPSHORT: alias for epm filelist
        epm_cmd=filelist
        ;;
    epmrl)                     # HELPSHORT: alias for epm repo list
        epm_cmd=repolist
        direct_args=1
        ;;
    epmu)                      # HELPSHORT: alias for epm update
        epm_cmd=update
        direct_args=1
        ;;
    epm|eepm)
        ;;
    epm.sh)
        ;;
    *)
        # epm by default
        # fatal "Unknown command: $progname"
        ;;
esac

# was called with alias name
[ -n "$epm_cmd" ] && PROGNAME="epm"

check_command()
{
    # do not override command
    [ -z "$epm_cmd" ] || return

# HELPCMD: PART: Base commands:
    case $1 in
    -i|install|add|i|it)         # HELPCMD: install package(s) from remote repositories or from local file
        epm_cmd=install
        ;;
    -e|-P|rm|del|remove|delete|uninstall|erase|purge|e)  # HELPCMD: remove (delete) package(s) from the database and the system
        epm_cmd=remove
        ;;
    -s|search|s|find|sr)                # HELPCMD: search in remote package repositories
        epm_cmd=search
        direct_args=1
        ;;
    -qp|qp|grep|query_package)     # HELPCMD: search in the list of installed packages
        epm_cmd=query_package
        direct_args=1
        ;;
    -qf|qf|-S|wp|which|belongs)     # HELPCMD: query package(s) owning file
        epm_cmd=query_file
        direct_args=1
        ;;

# HELPCMD: PART: Useful commands:
    reinstall)                # HELPCMD: reinstall package(s) from remote repositories or from local file
        epm_cmd=reinstall
        ;;
    Install)                  # HELPCMD: perform update package repo info and install package(s) via install command
        epm_cmd=install
        update_repo="--update"
        ;;
    -q|q|query)               # HELPCMD: check presence of package(s) and print this name (also --short is supported)
        epm_cmd=query
        ;;
    installed)                # HELPCMD: check presence of package(s) (like -q with --quiet)
        epm_cmd=installed
        ;;
    status)                   # HELPCMD: get status of package(s) (see epm status --help)
        epm_cmd=status
        direct_args=1
        ;;
    -sf|sf|filesearch|search-file)        # HELPCMD: search in which package a file is included
        epm_cmd=search_file
        ;;
    -ql|ql|filelist|get-files)          # HELPCMD: print package file list
        epm_cmd=filelist
        ;;
    -cl|cl|changelog)         # HELPCMD: show changelog for package
        epm_cmd=changelog
        ;;
    -qi|qi|info|show)         # HELPCMD: print package detail info (see epm info --help)
        epm_cmd=info
        ;;
    requires|deplist|depends|req|depends-on)     # HELPCMD: print package requires
        epm_cmd=requires
        ;;
    provides|prov)            # HELPCMD: print package provides
        epm_cmd=provides
        ;;
    whatdepends|rdepends|whatrequires|wd|required-by)   # HELPCMD: print packages dependences on that
        epm_cmd=whatdepends
        ;;
    whatprovides)             # HELPCMD: print packages provides that target
        epm_cmd=whatprovides
        ;;
    conflicts)                # HELPCMD: print package conflicts
        epm_cmd=conflicts
        ;;
    -qa|qa|ls|packages|list-installed|li)  # HELPCMD: print list of all installed packages
        epm_cmd=packages
        direct_args=1
        ;;
    list)                     # HELPCMD: print list of packages (see epm list --help)
        epm_cmd=list
        direct_args=1
        ;;
    # it is too hard operation, so just list name is very short for it
    list-available)           # HELPCMD: print list of all available packages
        epm_cmd=list_available
        direct_args=1
        ;;
    programs)                 # HELPCMD: print list of installed packages with GUI program(s) (they have .desktop files)
        epm_cmd=programs
        direct_args=1
        ;;
    assure)                   # HELPCMD: <command> [package] [version]: install package if command does not exist
        epm_cmd=assure
        ;;
    policy|resolve)           # HELPCMD: print detailed information about the priority selection of package
        epm_cmd=policy
        ;;

# HELPCMD: PART: Repository control:
    update|refresh|update-repo|ur)    # HELPCMD: update remote package repository databases
        epm_cmd=update
        direct_args=1
        ;;
    addrepo|ar|--add-repo)    # HELPCMD: add package repo (etersoft, autoimports, --disabled); run with param to get list
        epm_cmd=addrepo
        direct_args=1
        ;;
    repolist|sl|rl|listrepo|repo-list|list-repo|lr)  # HELPCMD: print repo list
        epm_cmd=repolist
        direct_args=1
        ;;
    repofix)                  # HELPCMD: <mirror>: fix paths in sources lists (ALT Linux only). use repofix etersoft/yandex/basealt for rewrite URL to the specified server
        epm_cmd=repofix
        direct_args=1
        ;;
    removerepo|remove-repo|rr)            # HELPCMD: remove package repo (shortcut for epm repo remove)
        epm_cmd=removerepo
        direct_args=1
        ;;
    repo)                     # HELPCMD: manipulate with repository list (see epm repo --help)
        epm_cmd=repo
        direct_args=1
        ;;
    check|fix|verify)         # HELPCMD: check local package base integrity and fix it
        epm_cmd=check
        direct_args=1
        ;;
    db)                       # HELPCMD: package database operations (see epm db --help)
        epm_cmd=db
        direct_args=1
        ;;
    dedup)                    # HELPCMD: remove unallowed duplicated pkgs (after upgrade crash)
        epm_cmd=dedup
        direct_args=1
        ;;
    full-upgrade)              # HELPCMD: update all system packages and kernel
        epm_cmd=full_upgrade
        direct_args=1
        ;;
    release-upgrade|upgrade-release|upgrade-system|release-switch)  # HELPCMD: upgrade/switch whole system to the release in arg (default: next (latest) release), use --offline for Fedora offline upgrade with reboot
        epm_cmd=release_upgrade
        direct_args=1
        ;;
    release-downgrade|downgrade-release|downgrade-system)           # HELPCMD: downgrade whole system to the release in arg (default: previuos release)
        epm_cmd=release_downgrade
        direct_args=1
        ;;
    kernel-update|kernel-upgrade|update-kernel|upgrade-kernel)      # HELPCMD: update system kernel to the last repo version
        epm_cmd=kernel_update
        direct_args=1
        ;;
    remove-old-kernels|remove-old-kernel)      # HELPCMD: remove old system kernels (exclude current or last two kernels)
        epm_cmd=remove_old_kernels
        direct_args=1
        ;;
    stats)                                      # HELPCMD: show statistics about repositories and installations
        epm_cmd=stats
        direct_args=1
        ;;
    commit)                                     # HELPCMD: commit all installed packages as new system image
        epm_cmd=commit
        direct_args=1
        ;;

# HELPCMD: PART: Other commands:
    clean|delete-cache|dc)                    # HELPCMD: clean local package cache
        epm_cmd=clean
        direct_args=1
        ;;
    restore)                  # HELPCMD: install (restore) packages need for the project (f.i. by requirements.txt)
        epm_cmd=restore
        direct_args=1
        ;;
    autoremove|package-cleanup)   # HELPCMD: auto remove unneeded package(s) Supports args for ALT: [--direct [libs|python|perl|libs-devel]]
        epm_cmd=autoremove
        direct_args=1
        ;;
    mark)                     # HELPCMD: mark package as manually or automatically installed or hold/unhold it (see epm mark --help)
        epm_cmd=mark
        direct_args=1
        ;;
    history)                  # HELPCMD: show a log of actions taken by the software management (see epm history --help)
        epm_cmd=history
        direct_args=1
        ;;
    autoorphans|--orphans|remove-orphans|remove-orphaned)    # HELPCMD: remove all packages not from the repository
        epm_cmd=autoorphans
        direct_args=1
        ;;
    upgrade|up|dist-upgrade)     # HELPCMD: performs upgrades of package software distributions
        epm_cmd=upgrade
        ;;
    Upgrade)                  # HELPCMD: force update package base, then run upgrade
        epm_cmd=Upgrade
        direct_args=1
        ;;
    Downgrade)                # HELPCMD: force update package base, then run downgrade [all] packages to the repo state
        epm_cmd=Downgrade
        ;;
    downgrade|distro-sync)    # HELPCMD: downgrade [all] packages to the repo state
        epm_cmd=downgrade
        ;;
    download|fetch|fc)        # HELPCMD: download package(s) file to the current dir
        epm_cmd=download
        ;;
# TODO: replace with install --simulate
    simulate)                 # HELPCMD: simulate install with check requires
        epm_cmd=simulate
        ;;
    audit)                    # HELPCMD: audits installed packages against known vulnerabilities
        epm_cmd=audit
        direct_args=1
        ;;
    #checksystem)              # HELPCMD: check system for known errors (package management related)
    #    epm_cmd=checksystem
    #    direct_args=1
    #    ;;
    site|url)                 # HELPCMD: open package's site in a browser (use -p for open packages.altlinux.org site)
        epm_cmd=site
        ;;
    ei|ik|epminstall|epm-install|selfinstall) # HELPCMD: install package(s) from Korinf (eepm by default)
        epm_cmd=epm_install
        direct_args=1
        ;;
    print)                    # HELPCMD: print various info, run epm print help for details
        epm_cmd=print
        direct_args=1
        ;;
    tool)                     # HELPCMD: run embedded tool (see epm tool --help)
        epm_cmd=tool
        direct_args=1
        ;;
    repack)                   # HELPCMD: repack rpm to local compatibility
        epm_cmd=repack
        ;;
    pack)                     # HELPCMD: pack tarball or dir to a rpm package
        epm_cmd=pack
        direct_args=1
        ;;
    moo)
        epm_cmd=moo
        direct_args=1
        ;;
    hedgehog)
        epm_cmd=hedgehog
        direct_args=1
        ;;
    prescription|recipe)      # HELPCMD: run prescription (a script to achieving the goal), run without args to get list
        epm_cmd=prescription
        direct_args=1
        ;;
    play)                     # HELPCMD: install the application from the official site (run without args to get list)
        epm_cmd=play
        direct_args=1
        ;;
    create-fake)             # HELPCMD: create fake rpm
        epm_cmd=create_fake
        direct_args=1
        ;;
    desktop)
        epm_cmd=desktop
        direct_args=1
        ;;

    checkpkg|integrity)       # HELPCMD: check package file integrity (checksum)
        epm_cmd=checkpkg
        ;;
    -h|--help|help)           # HELPOPT: print this help
        help=1
        phelp
        exit 0
        ;;
    *)
        return 1
        ;;
    esac
    return 0
}

check_option()
{
    # optimization
    case $1 in
    -*)
        # pass
        ;;
    *)
        return 1
        ;;
    esac

    case $1 in
    -v|--version)         # HELPOPT: print version
        [ -n "$epm_cmd" ] && return 1
        # check --short in all args
        echo "$ALL_ARGS" | grep -q " --short " && short="--short"
        [ -n "$short" ] && echo "$EPMVERSION" | sed -e 's|-.*||' && exit 0
        print_version
        exit 0
        ;;
    --verbose)            # HELPOPT: verbose mode
        verbose="--verbose"
        quiet=''
        ;;
    --debug)              # HELPOPT: more debug output mode
        debug="--debug"
        ;;
    --skip-installed)     # HELPOPT: skip already installed packages during install
        skip_installed=1
        ;;
    --skip-missed)        # HELPOPT: skip not installed packages during remove
        skip_missed=1
        ;;
    --show-command-only)  # HELPOPT: show command only, do not any action (supports install and remove ONLY)
        show_command_only=1
        ;;
    --quiet|--silent)     # HELPOPT: quiet mode (do not print commands before exec)
        quiet="--quiet"
        ;;
    --nodeps)             # HELPOPT: skip dependency check (during install/simulate and so on)
        nodeps="--nodeps"
        ;;
    --force)              # HELPOPT: force install/remove package (f.i., override)
        force="--force"
        ;;
    --full)               # HELPOPT: do full operation (f.i., use all packages from task, without excludes)
        full="--full"
        ;;
    --noremove|--no-remove)  # HELPOPT: exit if any packages are to be removed during upgrade
        noremove="--no-remove"
        ;;
    --allow-remove|--allow-erasing) # HELPOPT: allow removing conflicting packages during install
        noremove=""
        allow_remove="--allow-remove"
        ;;
    --no-stdin|--inscript)  # HELPOPT: don't read from stdin for epm args
        inscript=1
        ;;
    --dry-run|--simulate|--just-print|--no-act) # HELPOPT: print only (autoremove/autoorphans/remove only)
        dryrun="--dry-run"
        ;;
    --short)              # HELPOPT: short output (just 'package' instead 'package-version-release')
        short="--short"
        ;;
    --debian)             # HELPOPT: filter requires to non-library package names (for requires)
        debian="--debian"
        ;;
    --direct)              # HELPOPT: direct install package file from ftp (not via hilevel repository manager)
        direct="--direct"
        ;;
    --repack)              # HELPOPT: repack rpm package(s) before install
        repack="--repack"
        ;;
    --norepack)              # HELPOPT: don't repack rpm package(s) if it is by default before install
        norepack="--norepack"
        ;;
    --install)             # HELPOPT: install packed rpm package(s)
        install="--install"
        ;;
    --scripts)             # HELPOPT: include scripts in repacked rpm package(s) (see --repack or repacking when foreign package is installed)
        scripts="--scripts"
        ;;
    --noscripts)           # HELPOPT: disable scripts in install packages
        noscripts="--noscripts"
        ;;
    --save-only)            # HELPOPT: save the package/tarball after all transformations (instead of install it)
        save_only="--save-only"
        ;;
    --put-to-repo=*)          # HELPOPT: put the package after all transformations to the repo (--put-to-repo=/path/to/repo)
        put_to_repo="$(echo "$1" | sed -e 's|--put-to-repo=||')"
        ;;
    --update)              # HELPOPT: run update before install/upgrade
        [ -n "$direct_args" ] && return 1
        update_repo="--update"
        ;;
    --download-only)       # HELPOPT: download only the package/tarball (before any transformation)
        download_only="--download-only"
        ;;
    --url)                 # HELPOPT: print only URL instead of download package
        print_url="--url"
        ;;
    --parallel)            # HELPOPT: simultaneous downloading of packages
        parallel="--parallel"
        ;;
    --exclude=*)           # HELPOPT: exclude package(s) from upgrade/downgrade (comma separated)
        _excl="$(echo "$1" | sed -e 's|--exclude=||' -e 's|,| |g')"
        exclude="$exclude $_excl"
        ;;
    -y|--auto|--assumeyes|--non-interactive|--disable-interactivity)  # HELPOPT: non interactive mode
        non_interactive="--auto"
        interactive=""
        ;;
    --interactive)  # HELPOPT: interactive mode (ask before any operation)
        interactive="--interactive"
        non_interactive=""
        ;;
    --force-yes)           # HELPOPT: force yes in a danger cases (f.i., during release upgrade)
        force_yes="--force-yes"
        ;;
    --no-check-certificate)
        fatal "--no-check-certificate is a wget option. It is recommended never use it at all. Check the date or upgrade your system."
        ;;
    --force-overwrite)      # HELPOPT: force overwrite one package's file with another's file
        force_overwrite="--force-overwrite"
        ;;
    --norecommends|--no-recommends)  # HELPOPT: skip recommended packages during install
        norecommends="--norecommends"
        ;;
    --regex|--regexp)        # HELPOPT: treat search pattern as regular expression (for grep filter only)
        regexp="--regexp"
        ;;
    --manual-requires)       # HELPOPT: includes all package dependencies in the install/uninstall list
        manual_requires="--manual-requires"
        ;;
    -*)
        [ -n "$direct_args" ] && return 1
        [ -n "$pkg_options" ] && pkg_options="$pkg_options $1" || pkg_options="$1"
        ;;
    *)
        return 1
        ;;
    esac
    return 0
}

check_filenames()
{
    local opt
    for opt in "$@" ; do
        if [ -d "$opt" ] ; then
            has_space "$opt" && warning 'There are space(s) in directory path $opt, it is not supported. Skipped' && continue
            [ -n "$pkg_dirs" ] && pkg_dirs="$pkg_dirs $opt" || pkg_dirs="$opt"
        elif is_url "$opt" ; then
            has_space "$opt" && warning 'There are space(s) in URL $opt, it is not supported. Skipped' && continue
            [ -n "$pkg_urls" ] && pkg_urls="$pkg_urls $opt" || pkg_urls="$opt"
        # files can be with full path or have extension via .
        # hack for abs path: TODO: reasons
        elif { [ -f "$opt" ] && rhas "$opt" "[/\.]" ; } || { is_abs_path "$opt" && ! rhas "$opt" "[()]" ; } ; then
            has_space "$opt" && warning 'There are space(s) in filename $opt, it is not supported. Skipped' && continue
            [ -n "$pkg_files" ] && pkg_files="$pkg_files $opt" || pkg_files="$opt"
        else
            has_space "$opt" && warning 'There are space(s) in package name $opt, it is not supported. Skipped.' && continue
            rhas "$opt" "[*]" && warning 'There are forbidden symbols in package name $opt. Skipped.' && continue
            [ -n "$pkg_names" ] && pkg_names="$pkg_names $opt" || pkg_names="$opt"
        fi
        [ -n "$quoted_args" ] && quoted_args="$quoted_args \"$opt\"" || quoted_args="\"$opt\""
    done
}

# handle external EPM_OPTIONS
for opt in $EPM_OPTIONS ; do
        check_option "$opt"
done

FLAGENDOPTS=
# save all args for lookahead in check_option
ALL_ARGS=" $* "
# NOTE: can't use while read here: set vars inside
for opt in "$@" ; do

    [ "$opt" = "--" ] && FLAGENDOPTS=1 && continue

    if [ -z "$FLAGENDOPTS" ] ; then
        check_command "$opt" && continue
        check_option "$opt" && continue
    fi

    if [ -n "$direct_args" ] ; then
        [ -n "$quoted_args" ] && quoted_args="$quoted_args \"$opt\"" || quoted_args="\"$opt\""
    else
        # Note: will parse all params separately (no package names with spaces!)
        check_filenames "$opt"
    fi
done

if [ -n "$quiet" ] ; then
    verbose=''
    EPM_VERBOSE=''
fi

# fill
export EPM_OPTIONS="$nodeps $force $full $verbose $debug $quiet $interactive $non_interactive $parallel $save_only $download_only $force_overwrite $manual_requires $noscripts $scripts $dryrun $norecommends $noremove $allow_remove"

# if input is not console and run script from file, get pkgs from stdin too
if [ -z "$direct_args" ] && [ ! -n "$inscript" ] && [ -p /dev/stdin ] && [ "$EPMMODE" != "pipe" ] ; then
    for opt in $(withtimeout 10 cat) ; do
        # FIXME: do not work
        # workaround against # yes | epme
        [ "$opt" = "y" ] && break;
        [ "$opt" = "yes" ] && break;
        check_filenames $opt
    done
fi

# in common case dirs equals to names only suddenly
pkg_names=$(strip_spaces "$pkg_names $pkg_dirs")

pkg_filenames=$(strip_spaces "$pkg_files $pkg_names")

# Just debug
#echover "command: $epm_cmd"
#echover "pkg_files=$pkg_files"
#echover "pkg_names=$pkg_names"

print_short_help()
{
message '

Popular commands:
 epm search <name>          - search package by name
 epm install <package>      - install package
 epm full-upgrade           - do full upgrade (packages, kernel) of the system
 epm Upgrade                - upgrade all installed packages (Upgrade = update + upgrade)
 epm play [application]     - install the application (run without params to get list of available apps)
 epm qf (<command>|<path>)  - print what package contains this command (file)
 epm sf <name>              - search for the name in all files of all packages
 epm cl <package name>      - print changelog for the package
'
}

# Just printout help if run without args
if [ -z "$epm_cmd" ] ; then
    print_version >&2
    echo >&2
    args="$*"
    fatstr=$(eval_gettext "Unrecognized command in \$args arg(s)")
    if [ -z "$*" ] ; then
        fatstr=$(eval_gettext "That program needs be running with some command")
        print_short_help >&2
    fi
    echo "Run $(echocmd "$PROGNAME --help") to get help." >&2
    echo "Run $(echocmd "epm print info") to get some system and distro info." >&2
    fatal "$fatstr."
fi

# Use eatmydata for write specific operations
case $epm_cmd in
    update|upgrade|Upgrade|install|reinstall|remove|autoremove|kernel_update|release_upgrade|release_downgrade|check)
        set_eatmydata
        ;;
esac

case $epm_cmd in
    upgrade|Upgrade|install|reinstall|release_upgrade|release_downgrade)
        # only apt-rpm downloads packages to the cache itself (dnf etc. download in parallel already)
        if [ -n "$parallel" ] && [ "$PMTYPE" = "apt-rpm" ] && [ -z "$eget_backend" ] ; then
            is_command aria2 && eget_backend=aria2 && echo "Use installed aria2 to parallel package downloading."
            [ -z "$eget_backend" ] && is_command axel && eget_backend=axel && echo "Use installed axel to parallel package downloading."
            [ -n "$eget_backend" ] || info "It is better to install aria2 for parallel downloading."
        fi
        ;;
esac

[ -n "$verbose$EPM_VERBOSE" ] && showcmd "$0 $*"

# Run helper for command with natural args
eval epm_$epm_cmd $quoted_args
# return last error code (from subroutine)
}
epm_main "$@"

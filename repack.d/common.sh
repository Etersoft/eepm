#!/bin/sh

# kind of hack: inheritance --force from main epm
echo "$EPM_OPTIONS" | grep -q -- "--nodeps" && nodeps="--nodeps"
echo "$EPM_OPTIONS" | grep -q -- "--verbose" && verbose="--verbose"

fatal()
{
    echo "FATAL: $*" >&2
    exit 1
}

info()
{
    echo "$*" >&2
}

warning()
{
    echo "WARNING: $*" >&2
}

# compatibility layer

# print ELF class of the file (32 or 64), fail if it is not an ELF file
# reads the header with od (coreutils), so it does not need the file utility
# the same as get_elf_class in bin/epm-sh-functions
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

# check if <arg> is a real command
is_command()
{
    epm tool which "$1" >/dev/null
}

# add realpath if missed
if ! is_command realpath ; then
realpath()
{
    [ -n "$*" ] || return
    readlink -f "$@"
}
fi

# add subst if missed
if ! is_command subst ; then
subst()
{
    sed -i -e "$@"
}
fi

is_abs_path()
{
    echo "$1" | grep -q "^/"
}

# Remove file(s) from the file system and from spec
# Usage: remove_file <path_to_file_or_pattern>
remove_file()
{
    local file_pattern="$1"
    [ -n "$file_pattern" ] || return

    for file in $BUILDROOT$file_pattern ; do
        [ -e "$file" ] || [ -L "$file" ] || continue

        rm -v "$file"

        [ "${EPM_REPACK_BACKEND:-}" != deb ] || continue

        local relative_file="${file#"$BUILDROOT"}"

        subst "s|^$relative_file$||" $SPEC
        subst "s|^\"$relative_file\"$||" $SPEC
        subst "s|^\(%config.*\) $relative_file$||" $SPEC
        subst "s|^\(%config.*\) \"$relative_file\"$||" $SPEC
    done
}


is_dir_empty()
{
    [ -z "$(ls -A "$1")" ]
}

is_url()
{
    echo "$1" | grep -q "^[filehtps]*:/"
}

# ["version"]
parse_json_value()
{
    local field="$1"
    echo "$field" | grep -q -E "^\[" || field='["'$field'"]'
    epm --inscript tool json -b | grep -m1 -F "$field" | sed -e 's|.*[[:space:]]||' | sed -e 's|"\(.*\)"|\1|g'
}

# URL/file ["version"]
get_json_value()
{
    epm tool json --get-json-value "$1" "$2"
}


estrlist()
{
    epm --quiet tool estrlist "$@"
}


# Move file to a new place
move_file()
{
    local from="$1"
    local to="$2"
    [ -e "$BUILDROOT$from" ] || return
    mkdir -p "$(dirname "$BUILDROOT$to")" || return
    cp -av "$BUILDROOT$from" "$BUILDROOT$to" || return
    remove_file "$from"
    pack_file "$to"
    # try remove dir if empty
    is_dir_empty "$(dirname "$BUILDROOT$from")" && remove_dir "$(dirname "$BUILDROOT$from")"
    true
}

# Move dir contents to a new place (replaces paths in spec)
move_dir()
{
    local from="$1"
    local to="$2"
    [ -d "$BUILDROOT$from" ] || return
    mkdir -p "$BUILDROOT$to"
    echo "Moving $from/* to $to/ ..."
    mv -v "$BUILDROOT$from"/* "$BUILDROOT$to/"
    rmdir "$BUILDROOT$from" 2>/dev/null || rm -rv "$BUILDROOT$from"
    [ "${EPM_REPACK_BACKEND:-}" != deb ] || return 0
    subst "s|$from|$to|g" $SPEC
    true
}

# Remove dir (recursively) from the file system and from spec
remove_dir()
{
    local file="$1"
    [ -n "$file" ] || return 0
    [ -d "$BUILDROOT$file/" ] || return 0

    # canonicalize
    file="$(echo "$file" | sed -e 's|/*$||')"

    echo "Removing $file dir ..."
    # ensure traversability first (mode 600 dirs can't be entered)
    chmod u+rwx "$BUILDROOT$file" 2>/dev/null
    chmod -R u+rwX "$BUILDROOT$file/" 2>/dev/null
    rm -r "$BUILDROOT$file/"
    [ "${EPM_REPACK_BACKEND:-}" != deb ] || return 0
    # %dir "/icons/"
    subst "s|^%dir $file/*$||" $SPEC
    subst "s|^%dir \"$file/*\"$||" $SPEC
    # %dir "/icons/some..."
    subst "s|^%dir $file/.*$||" $SPEC
    subst "s|^%dir \"$file/.*\"$||" $SPEC
    # "/icons/"
    subst "s|^$file/*$||" $SPEC
    subst "s|^\"$file/*\"$||" $SPEC
    # "/icons/some..."
    subst "s|^$file/.*||" $SPEC
    subst "s|^\"$file/.*\"$||" $SPEC
    subst "s|^\(%config.*\) $file$||" $SPEC
    subst "s|^\(%config.*\) \"$file\"$||" $SPEC
    subst "s|^\(%config.*\) $file/.*||" $SPEC
    subst "s|^\(%config.*\) \"$file/.*\"$||" $SPEC
}

has_space()
{
    [ "${1/ /}" != "$1" ]
}

has_wildcard()
{
    [ "${1/\*/}" != "$1" ]
}

# Check binary file for a pattern (including \xNN bytes).
# Usage: check_binary <file> <pattern>
check_binary()
{
    [ -f "$1" ] && LC_ALL=C grep -aqP "$2" "$1"
}

# Patch binary file: replace old_string with new_string (padded with nulls)
# Usage: patch_binary <file> <old_string> <new_string>
patch_binary()
{
    local file="$1"
    local old="$2"
    local new="$3"

    [ -f "$file" ] || return 1

    local old_len=${#old}
    local new_len=${#new}

    if [ $new_len -gt $old_len ] ; then
        fatal "patch_binary: new string ($new_len chars) is longer than old string ($old_len chars)"
    fi

    # Calculate padding (nulls needed)
    local pad_len=$((old_len - new_len))
    local padding=""
    local i=0
    while [ $i -lt $pad_len ] ; do
        padding="${padding}\\x00"
        i=$((i + 1))
    done

    # Use printf to generate sed script with proper null bytes, pipe to sed -f -
    printf 's|%s|%s%s|g' "$old" "$new" "$padding" | sed -i -f - "$file"
}

# Add file to spec (if missed)
# Usage: pack_file <path_to_file>
pack_file()
{
    [ "${EPM_REPACK_BACKEND:-}" != deb ] || return 0
    local file="$1"
    [ -n "$file" ] || return
    grep -q "^$file$" $SPEC && return
    grep -q "\"$file\"" $SPEC && return
    has_space "$file" && file="\"$file\""
    subst "s|%files|%files\n$file|" $SPEC
}

# Mark file as %config(noreplace) in spec so user changes survive package update
# Usage: mark_config_noreplace <path>
mark_config_noreplace()
{
    local file="$1"
    [ -n "$file" ] || return
    # drop %config added for deb conffiles
    subst "s|^%config \"$file\"$|\"$file\"|" $SPEC
    subst "s|\"$file\"|%config(noreplace) \"$file\"|" $SPEC
    subst "s|^$file$|%config(noreplace) $file|" $SPEC
}

# Add dir (only dir) to spec (if missed)
# Usage: pack_dir <path_to_dir>
pack_dir()
{
    [ "${EPM_REPACK_BACKEND:-}" != deb ] || return 0
    local file="$1"
    [ -n "$file" ] || return
    # Check if already listed as %dir (quoted or unquoted)
    grep -q "^%dir[[:space:]]$file/*$" $SPEC && return
    grep -q "^%dir[[:space:]]\"$file/*\"$" $SPEC && return
    # Check if listed as file entry (will be converted to %dir later by generic.sh)
    grep -q "^\"$file\"$" $SPEC && return
    grep -q "^$file$" $SPEC && return
    has_space "$file" && file="\"$file\""
    subst "s|%files|%files\n%dir $file|" $SPEC
}

__is_dir()
{
    case "$1" in
        */) return 0 ;;
    esac
    return 1
}

# Usage: <local file> </abs/path/to/file>
install_file()
{
    local src="$1"
    local dest="$2"

    if __is_dir "$dest" || [ -d "$BUILDROOT/$dest" ] ; then
        mkdir -p "$BUILDROOT/$dest" || return
        dest="$(basename "$src")"
    else
        mkdir -p "$BUILDROOT/$(dirname "$dest")" || return
        rm -f "$BUILDROOT$dest" 2>/dev/null
    fi

    if is_url "$src" ; then
        epm tool eget -O "$BUILDROOT$dest" "$src" || fatal "Can't download $src to install to $dest"
    elif [ "$src" = "/dev/stdin" ] ; then
        cp "$src" "$BUILDROOT/$dest" || return
    elif is_abs_path "$src" ; then
        cp "$BUILDROOT/$src" "$BUILDROOT/$dest" || return
    else
        cp "$src" "$BUILDROOT/$dest" || return
    fi

    chmod 0644 "$BUILDROOT/$dest"
    pack_file "$dest"
}

# Create target file from file
# Usage: echo "text" | create_file /abs/path/to/file
create_file()
{
    local t="$1"
    install_file /dev/stdin "$t"
}

create_exec_file()
{
    create_file "$1"
    chmod a+x "$BUILDROOT/$1"
}


__check_target_bin()
{
    local name="$1"
    local target="$2"
    if is_abs_path "$target" ; then
        # if target does not exist
        if [ ! -e "$BUILDROOT$target" ] ; then
            [ -n "$debug" ] || ls -l "$(dirname "$BUILDROOT$target")"
            fatal "fatal on broken link creating (missed target $target for add_bin_*_command)"
        fi
        chmod -v 0755 "$BUILDROOT$target" || fatal
    else
        # if target is a relative, skiping when /usr/bin/$name exists
        [ -e "$BUILDROOT/usr/bin/$name" ] && echo "Skipping /usr/bin/$name with relative target $target ..." && return 1
    fi
    return 0
}

add_bin_link_command()
{
    local name="$1"
    local target="$2"
    [ -n "$name" ] || name="$PRODUCT"
    [ -n "$target" ] || target="$PRODUCTDIR/$name"
    [ "$name" = "$target" ] && return

    __check_target_bin "$name" "$target" || return 0
    mkdir -p "$BUILDROOT/usr/bin/"
    ln -snf "$target" "$BUILDROOT/usr/bin/$name" || return
    pack_file "/usr/bin/$name"
}


add_bin_exec_command()
{
    local name="$1"
    local target="$2"
    [ -n "$name" ] || name="$PRODUCT"
    [ -n "$target" ] || target="$PRODUCTDIR/$name"
    [ "$name" = "$target" ] && return

    __check_target_bin "$name" "$target" || return 0
    cat <<EOF | create_exec_file "/usr/bin/$name"
#!/bin/sh
exec "$target" "\$@"
EOF
}

add_bin_cdexec_command()
{
    local name="$1"
    local target="$2"
    [ -n "$name" ] || name="$PRODUCT"
    [ -n "$target" ] || target="$PRODUCTDIR/$name"
    [ "$name" = "$target" ] && return

    __check_target_bin "$name" "$target" || return 0
    cat <<EOF | create_exec_file "/usr/bin/$name"
#!/bin/sh
cd "$(dirname "$target")" || exit
exec ./"$(basename "$target")" "\$@"
EOF
}

# move files to $PRODUCTDIR
move_to_opt()
{
    local sdir rdir i

    if [ -z "$1" ] ; then
        local from
        from="/usr/share/$PRODUCTCUR"
        [ -d "$BUILDROOT$from" ] || from="/usr/share/$PRODUCT"
        [ -d "$BUILDROOT$from" ] || from="/usr/lib/$PRODUCT"
        [ -d "$BUILDROOT$from" ] || from="/$(echo opt/*)"
        sdir="$BUILDROOT$from"
    elif has_space "$1" ; then
        sdir="$BUILDROOT$1"
    elif [ "$1" = "/" ] ; then
        local sfiles
        sfiles="$(echo $BUILDROOT/*)"
        sdir="$BUILDROOT/tmp"
        mkdir $sdir
        mv $sfiles $sdir

    else
        sdir=''
        for i in "$@" ; do
            # workaround for wildcards in from
            sdir="$(echo $BUILDROOT$i)"
            [ -d "$sdir" ] && break
        done
    fi

    [ -d "$sdir" ] || return 1 #fatal "Can't find any dir from $from list"

    rdir="$(echo "$sdir" | sed -e "s|^$BUILDROOT||")"
    [ -n "$rdir" ] || return 1 #fatal "Can't resolve $from in $BUILDROOT"
    [ -d "$BUILDROOT$rdir" ] || return 1 #fatal "Can't resolve $from in $BUILDROOT"

    # already there
    [ "$rdir" = "$PRODUCTDIR" ] && return

    [ -d "$BUILDROOT$PRODUCTDIR/" ] && return 1
    echo "Moving $rdir to $PRODUCTDIR ..."
    mkdir -p "$BUILDROOT$(dirname "$PRODUCTDIR")/"
    mv "$BUILDROOT$rdir" "$BUILDROOT$PRODUCTDIR/"
    if [ "$1" = "/" ] ; then
        rdir="/"
        subst "s|^$rdir|$PRODUCTDIR/|" $SPEC
        subst "s|^\"$rdir|\"$PRODUCTDIR/|" $SPEC
        pack_dir "$PRODUCTDIR"
        return
    fi
    subst "s|%dir $rdir|%dir $PRODUCTDIR|" $SPEC
    subst "s|%dir \"$rdir|%dir \"$PRODUCTDIR|" $SPEC
    subst "s|\(%config.*\) $rdir|\1 $PRODUCTDIR|" $SPEC
    subst "s|\(%config.*\) \"$rdir|\1 \"$PRODUCTDIR|" $SPEC
    subst "s|^$rdir|$PRODUCTDIR|" $SPEC
    subst "s|^\"$rdir|\"$PRODUCTDIR|" $SPEC

    pack_dir "$PRODUCTDIR"
}

# remove absolute path from desktop file
fix_desktop_file()
{
    local from="$1"
    local to="$2"
    [ -n "$from" ] || from="$PRODUCTDIR/$PRODUCT"
    [ -n "$to" ] || to="$(basename "$from")"
    subst "s|$from|$to|" $BUILDROOT/usr/share/applications/*.desktop
    chmod -v 0644 $BUILDROOT/usr/share/applications/*.desktop
}

fix_chrome_crashpad()
{
    local crashpad="$1"
    [ -n "$crashpad" ] || crashpad="$PRODUCTDIR/chrome_crashpad_handler"
    [ -f "$BUILDROOT$crashpad" ] || return 0
    chmod -v 0755 "$BUILDROOT$crashpad"
}

fix_chrome_sandbox()
{
    local sandbox="$1"
    # Set SUID for chrome-sandbox if userns_clone is not supported
    # CHECKME: Also userns can be enabled via sysctl-conf-userns package install
    userns_path='/proc/sys/kernel/unprivileged_userns_clone'
    userns_val="$(cat $userns_path 2>/dev/null)"
    #[ "$userns_val" = '1' ] && return
    if ! [ -n "$sandbox" ] ; then
        sandbox="$PRODUCTDIR/chrome-sandbox"
        [ -e "$BUILDROOT$sandbox" ] || sandbox="$PRODUCTDIR/chrome_sandbox"
    fi
    [ -e "$BUILDROOT$sandbox" ] || return 0
    chmod -v 4711 "$BUILDROOT$sandbox"
}

__add_tag_after_d()
{
    [ "${EPM_REPACK_BACKEND:-}" != deb ] || fatal "RPM metadata helper used in native DEB: $*"
    subst "s|^\(Distribution:.*\)|\1\n$*|" $SPEC
}

add_requires()
{
    [ -n "$1" ] || return
    if [ "${EPM_REPACK_BACKEND:-}" = deb ] ; then
        perl "$EPM_DEB_CONTROL_HELPER" add "$BUILDROOT/DEBIAN/control" Depends "$@"
        return
    fi
    [ "$(epm print info -s)" = "alt" ] || return 0
    __add_tag_after_d "Requires: $*"
}

add_directrequires()
{
    [ -n "$1" ] || return
    __add_tag_after_d "Requires: $*"
}

add_conflicts()
{
    [ -n "$1" ] || return
    __add_tag_after_d "Conflicts: $*"
}

add_obsoletes()
{
    [ -n "$1" ] || return
    __add_tag_after_d "Obsoletes: $*"
}

# Usage: set_alt_alternatives PRIORITY ALTERNATIVE_PATH ...
set_alt_alternatives()
{
    local priority="$1"
    local alternative
    shift
    subst "s|%files|%files\n/etc/alternatives/packages.d/$PRODUCT|" "$SPEC"
    mkdir -p "$BUILDROOT/etc/alternatives/packages.d/"
    : > "$BUILDROOT/etc/alternatives/packages.d/$PRODUCT"
    for alternative in "$@" ; do
        # Versioned file provides are not supported by eepm-rpm-build.
        add_provides "$alternative"
        printf '%s\t%s\t%s\n' "$alternative" "/usr/bin/$PRODUCT" "$priority" >> "$BUILDROOT/etc/alternatives/packages.d/$PRODUCT"
    done
}

set_alt_browser_alternatives()
{
    add_provides webclient
    set_alt_alternatives "$1" /usr/bin/xbrowser /usr/bin/x-www-browser
}

set_alt_terminal_alternatives()
{
    add_provides x-terminal-emulator xvt
    set_alt_alternatives "$1" /usr/bin/xvt /usr/bin/x-terminal-emulator
}

add_provides()
{
    [ -n "$1" ] || return
    __add_tag_after_d "Provides: $*"
}

add_obsoletes()
{
    [ -n "$1" ] || return
    __add_tag_after_d "Obsoletes: $*"
}

# for checking in epm-repack-rpm
add_forced_requires()
{
    local i
    for i in "$@" ; do
        add_provides "epm-forced-req($i)"
    done
}


# libstdc++.so.6 -> libstdc++.so.6()(64bit)
add_unirequires()
{
    [ -n "$1" ] || return

    # cache arch
    [ -z "$EPMARCH" ] && EPMARCH="$(epm print info -b)"

    local reqs=''
    # FIXME: use package arch, not system arch
    if [ "$EPMARCH" = "64" ] ; then
        while IFS= read -r file ; do
            if [ "$(get_elf_class "$file")" = "32" ] ; then
                X32_ARCH="true"
                break
            fi
        done < <(find "$BUILDROOT" -type f -executable)
        local req
        for req in $* ; do
            reqs="$reqs $req"
            if [ "$X32_ARCH" != "true" ] ; then
                echo "$req" | grep "^lib.*\.so" | grep -q -v -F "(64bit)" && reqs="$reqs"'()(64bit)'
            fi
        done
    else
        reqs="$*"
        echo "$reqs" | grep -F "(64bit)" && fatal "Unsupported (64bit) on $(epm print info -a) arch."
    fi
    # don't quote here
    add_directrequires $reqs
    add_forced_requires $reqs
}

install_requires()
{
    [ -n "$1" ] || return
    if [ "$(epm print info -s)" = "alt" ] ; then
        epm install --skip-installed --no-remove "$@" || fatal "Can't install requires packages."
    fi
}


add_electron_deps()
{
    # disable autoupdate (electron-updater)
    remove_file $PRODUCTDIR/resources/app-update.yml

    fix_chrome_sandbox

    add_unirequires "file grep sed which xdg-utils xprop"
}

__get_binary_requires()
{
    local fdir="$1"
    local d
    local findex

    # load ignored paths from file (persisted across script invocations)
    [ -f "$BUILDROOT/.eepm_ignore_lib_path" ] && EEPM_IGNORE_LIB_PATH="$EEPM_IGNORE_LIB_PATH $(cat "$BUILDROOT/.eepm_ignore_lib_path" | tr '\n' ' ')"

    # prepare case for ignored path
    for d in $EEPM_IGNORE_LIB_PATH ; do
       info "  Skipping $d ..."
       findex="$findex -type d -path $BUILDROOT$d -prune -o"
    done

    # *.musl.node: Node native addons built for musl carry NEEDED libc.so (musl
    # SONAME), unsatisfiable on glibc; never loaded anyway (Node uses *.glibc.node).
    info "  Getting executable requires ..."
    find "$fdir" $findex -type f -executable ! -name "*.musl.node" | (
        set --
        while IFS= read -r filename ; do
            set -- "$@" "$filename"
        done
        [ "$#" -eq 0 ] || epm req --short "$@" </dev/null 2>/dev/null
    )

    info "  Getting libs requires ..."
    find "$fdir" $findex -type f -name "lib*.so*" ! -name "*.musl.node" | (
        set --
        while IFS= read -r filename ; do
            set -- "$@" "$filename"
        done
        [ "$#" -eq 0 ] || epm req --short "$@" </dev/null 2>/dev/null
    )
}

__get_library_provides()
{
    local fdir="$1"

    epm assure objdump binutils >&2 || fatal "Can't install needed binutils package"

    info "  Getting internal provides ..."
    find "$fdir" -name "lib*.so*" | while IFS= read -r libso ; do
        a="" objdump -p "$libso" | grep "SONAME" | sed -e 's|.* ||'
        basename "$libso"
    done

    [ -f "$BUILDROOT/.eepm_ignore_lib_requires" ] && cat "$BUILDROOT/.eepm_ignore_lib_requires"
}

# fast hack to get all extra soname list
get_libs_requires()
{
    local libreqlist=$(mktemp)
    local libpreslist=$(mktemp)
    local fdir="$BUILDROOT/$1"

    # load ignored libs from file
    [ -f "$BUILDROOT/.eepm_ignore_lib_requires" ] && EEPM_IGNORE_LIB_REQUIRES="$(cat "$BUILDROOT/.eepm_ignore_lib_requires" | tr '\n' ' ')"

    __get_binary_requires "$fdir" | LANG=C sort -u >$libreqlist
    estrlist reg_wordexclude "$EEPM_IGNORE_LIB_REQUIRES" "$(cat $libreqlist | tr '\n' ' ')" >$libreqlist
    if [ -n "$verbose" ] ; then
        info "  List of binary and libs requires:"
        info "$(cat $libreqlist | xargs -n1000)"
        info "  End of the list binary and libs requires."
    fi

    __get_library_provides "$fdir" | LANG=C sort -u >$libpreslist
    estrlist reg_wordexclude "$(cat $libpreslist | xargs -n1000)" "$(cat $libreqlist | tr '\n' ' ')" >$libreqlist
    if [ -n "$verbose" ] ; then
        info "  List of libraries provided:"
        info "$(cat $libpreslist | xargs -n1000)"
        info "  End of the provided libraries list."

        info "  List of ignored libraries:"
        info "$EEPM_IGNORE_LIB_REQUIRES $(cat $libpreslist | xargs -n1000)"
        info "  End of the ignored libraries."
    fi

    # print out result
    LANG=C join -v2 $libpreslist $libreqlist
    rm -f $libreqlist $libpreslist
}

# cancel adding libs requires
stop_libs_requires()
{
    touch "$BUILDROOT/.eepm_stop_libs_requires"
}

# warn about UPX-packed binaries: their linked libraries are hidden inside the
# compressed image, so soname autodetection silently misses all dependencies
warn_upx_binaries()
{
    local f found=''
    while IFS= read -r f ; do
        # UPX-packed files carry this banner string in the stub
        if LANG=C grep -qa 'This file is packed with the UPX' "$f" 2>/dev/null ; then
            warning "UPX-packed binary: ${f#$BUILDROOT}"
            found=1
        fi
    done <<EOF
$(find "$BUILDROOT" -type f -executable)
EOF
    [ -n "$found" ] || return 0
    warning "UPX compression hides linked libraries: dependency autodetection will miss them. Add Requires manually (or unpack the binary with: upx -d)."
}

add_libs_requires()
{
    [ -f "$BUILDROOT/.eepm_stop_libs_requires" ] && return 0

    local ll
    [ -n "$nodeps" ] && info "Skipping any requires detection ..." && return
    info "Scanning for required libs soname ..."
    get_libs_requires | xargs -n6 echo | grep -ve '^$' | while read ll ; do
        info "Requires: $ll"
        add_directrequires "$ll" </dev/null
    done
}

# TODO: improve for other arch
get_path_by_soname()
{
    local libdir
    for libdir in /usr/lib/x86_64-linux-gnu /usr/lib64 /lib64 ; do
        [ -r $libdir/$1 ] && echo "$libdir/$1" && return
    done
    return 1
}


is_soname_present()
{
    get_path_by_soname "$1" >/dev/null
}

# TODO: remove
filter_from_requires()
{
    # ALT specific only
    [ "$(epm print info -s)" = "alt" ] || return 0
    # hack for uncompatible rpm-build
    [ -n "$EPM_RPMBUILD" ] && return
    local i
    for i in "$@" ; do
        local ti="$(echo "$i" | sed -e 's|^/|\\\\/|' -e 's|\([^\]\)/|\1\\\\/|g')"
        subst "1i%filter_from_requires /^$ti.*/d" $SPEC
    done
}

ignore_lib_requires()
{
   #if [ -z "$EPM_RPMBUILD" ] ; then
   #    filter_from_requires "$@"
   #    return
   #fi

   echo "$@" | xargs -n1 >> "$BUILDROOT/.eepm_ignore_lib_requires"
}

ignore_library_path()
{
   EEPM_IGNORE_LIB_PATH="$EEPM_IGNORE_LIB_PATH $@"
   echo "$@" | xargs -n1 >> "$BUILDROOT/.eepm_ignore_lib_path"
}

skip_deb_dh_strip_nondeterminism()
{
   # epm-repack-deb reads this sidecar marker when converting the generated rpm to deb.
   # Keep the marker outside BUILDROOT so it does not get packaged.
   touch "$(dirname "$(dirname "$SPEC")")/.eepm_skip_deb_dh_strip_nondeterminism"
}


add_findreq_skiplist()
{
    # ALT specific only
    [ "$(epm print info -s)" = "alt" ] || return 0
    # hack for uncompatible rpm-build
    [ -n "$EPM_RPMBUILD" ] && return
    local i
    for i in "$@" ; do
        subst "1i%add_findreq_skiplist $i" $SPEC
    done
}

set_autoreq()
{
    if cat $SPEC | grep -q "^AutoReq:" ; then
        subst "s|^AutoReq:.*|AutoReq: $*|" $SPEC
    else
        subst "1iAutoReq: $*" $SPEC
    fi
}

set_autoprov()
{
    if cat $SPEC | grep -q "^AutoProv:" ; then
        subst "s|^AutoProv:.*|AutoProv: $*|" $SPEC
    else
        subst "1iAutoProv: $*" $SPEC
    fi
}

# Replace release suffix (after epm1.repacked.) in spec
# Usage: set_release_suffix NEW_SUFFIX
# epm1.repacked.1 -> epm1.repacked.NEW_SUFFIX
set_release_suffix()
{
    local suffix="$1"
    [ -n "$suffix" ] || return
    subst "s|^Release: epm[0-9]*\.repacked\.[^[:space:]]*|Release: epm1.repacked.$suffix|" $SPEC
}

# https://bugzilla.altlinux.org/42189
fix_cpio_bug_links()
{
    # ALT specific only
    [ "$(epm print info -s)" = "alt" ] || return 0

    local rlink
    find -type l | while read link ; do
        rlink="$(readlink "$link")"
        echo "$rlink" | grep -E "^(etc|var|opt|usr)/" || continue
        echo "Fixing cpio ALT bug 42189 in $link <- $rlink" >&2
        ln -snfv "/$rlink" "$link"
    done
}

# by default check in $PRODUCTDIR
use_system_xdg()
{
    local prod="$1"
    [ -n "$prod" ] || prod="$PRODUCTDIR"
    # replace embedded xdg tools
    for i in $prod/{xdg-mime,xdg-settings} ; do
        [ -s "$BUILDROOT$i" ] || continue
        ln -snfv "/usr/bin/$(basename "$i")" "$BUILDROOT$i"
    done
}

get_desktop_value()
{
    local DESKTOPFILE="$1"
    local FIELD="$2"
    cat "$DESKTOPFILE" | grep "^$FIELD=" | head -n1 | sed -e 's|^'"$FIELD"'=||' -e 's| .*||'
}

# copied from epm play common

is_pkg_enough()
{
    local PKG="$1"
    local needed="$2"
    # epm print enough package version "$PKG" "$needed"
    epm status --installed "$PKG" "$needed"
}

# arg: minimal require of libstdc++ version
# return true is we have such version
is_stdcpp_enough()
{
    local needed="$1"
    local STDCPKG="libstdc++"
    epm status --installed $STDCPKG || STDCPKG="libstdc++6"

    is_pkg_enough $STDCPKG $needed
}

if [ "${EPM_REPACK_BACKEND:-}" = deb ] ; then
    . "$(dirname "$0")/common-deb.sh"
fi

[ -d "$BUILDROOT" ] || fatal "Run me only via epm repack <package>"

[ -n "$PRODUCT" ] || PRODUCT="$(basename $0 .sh)"

[ -n "$PRODUCTCUR" ] || PRODUCTCUR="$PRODUCT"
[ -n "$PRODUCTDIR" ] || PRODUCTDIR="/opt/$PRODUCTCUR"

[ -d "$BUILDROOT$PRODUCTDIR" ] && pack_dir "$PRODUCTDIR"


# like /opt/yandex/browser
if [ -n "$PRODUCTDIR" ] && [ "$(dirname "$PRODUCTDIR" )" != "/" ] && [ "$(dirname "$(dirname "$PRODUCTDIR" )" )" != "/" ] ; then #"
   [ -n "$PRODUCTBASEDIR" ] || PRODUCTBASEDIR="$(dirname "$PRODUCTDIR")"
fi

[ -d "$BUILDROOT$PRODUCTBASEDIR" ] && [ "$PRODUCTBASEDIR" != "/usr/lib" ] && pack_dir "$PRODUCTBASEDIR"

[ -n "$PREINSTALL_PACKAGES" ] && install_requires $PREINSTALL_PACKAGES

[ -n "$UNIREQUIRES" ] && add_unirequires $UNIREQUIRES

true

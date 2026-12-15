#!/usr/bin/env bats

@test "kyodialog packages the private PyPDF3 module used by its CUPS prefilter" {
    local root="$BATS_TEST_TMPDIR/root"
    local spec="$BATS_TEST_TMPDIR/package.spec"
    local data=/usr/share/kyocera9.4
    local bundle="$data/Python/PyPDF3-1.0.6"
    local filter="$root/usr/lib/cups/filter/kyofilter_pre_H"
    mkdir -p "$(dirname "$filter")" "$root$bundle/PyPDF3" "$root$bundle/PyPDF3.egg-info" "$root$data/ppd9.4"
    touch "$root$bundle/PyPDF3/__init__.py" "$root$bundle/PyPDF3.egg-info/PKG-INFO"
    touch "$root$bundle/LICENSE" "$root$data/appicon_H.png"
    printf '%s\n' 'def b_(s): return s.encode("latin1")' 'assert b_("\c") == bytes([92, 99])' > "$root$bundle/PyPDF3/generic.py"
    printf '%s\n' 'import sys' 'from PyPDF3 import PdfFileReader' 'import pkg_resources' > "$filter"
    printf '%s\n' 'Version: 9.4' 'Distribution: test' '%files' "$bundle/PyPDF3/__init__.py" \
        "$bundle/PyPDF3.egg-info/PKG-INFO" "$bundle/LICENSE" > "$spec"

    run bash "$BATS_TEST_DIRNAME/../../repack.d/kyodialog.sh" "$root" "$spec"
    [ "$status" -eq 0 ]
    [ -f "$root$data/PyPDF3/__init__.py" ]
    [ -f "$root$data/PyPDF3/LICENSE" ]
    run python3 -W error "$root$data/PyPDF3/generic.py"
    [ "$status" -eq 0 ]
    grep -Fx "$data/PyPDF3/__init__.py" "$spec"
    ! grep -F 'egg-info' "$spec"
    grep -Fx "sys.path.insert(0, '$data')" "$filter"
    grep -Fx 'from packaging.version import parse' "$filter"
}

@test "kyodialog phase 10 exposes one set of PPDs through the vendor and CUPS paths" {
    local root="$BATS_TEST_TMPDIR/root"
    local spec="$BATS_TEST_TMPDIR/package.spec"
    local data=/usr/share/kyocera10.1
    mkdir -p "$root$data/ppd10.1"
    touch "$root$data/ppd10.1/model.ppd" "$root$data/appicon_X.png"
    printf '%s\n' 'Version: 10.1' 'Distribution: test' '%files' "$data/ppd10.1/model.ppd" > "$spec"

    run bash "$BATS_TEST_DIRNAME/../../repack.d/kyodialog.sh" "$root" "$spec"
    [ "$status" -eq 0 ]
    [ -f "$root/usr/share/pixmaps/kyodialog10.1.png" ]
    local ppd="$root/usr/share/ppd/kyocera/model.ppd"
    [ "$root/usr/share/kyocera/ppd10.1/model.ppd" -ef "$ppd" ]
    [ "$root/usr/share/cups/model/kyocera/model.ppd" -ef "$ppd" ]
    grep -Fx "$data/ppd10.1" "$spec"
    grep -Fx '/usr/share/kyocera' "$spec"
    grep -Fx '/usr/share/cups/model/kyocera' "$spec"
}

@test "kyocera-sane links versioned backends and replaces vendor USB permissions" {
    local root="$BATS_TEST_TMPDIR/root"
    local spec="$BATS_TEST_TMPDIR/package.spec"
    local sane=/usr/lib64/sane
    local rules=/usr/lib/udev/rules.d
    mkdir -p "$root$sane" "$root$rules"
    touch "$root$sane/libsane-kyocera.so.1.3.1" "$root$sane/libsane-kyocera_wc3.so.1.0.2"
    touch "$root$rules/40-scanner-permissions.rules"
    printf '%s\n' 'Version: 2.3' 'Distribution: test' '%files' "$rules/40-scanner-permissions.rules" > "$spec"

    cd "$root"
    run bash "$BATS_TEST_DIRNAME/../../repack.d/kyocera-sane.sh" "$root" "$spec"
    [ "$status" -eq 0 ]
    [ "$root$sane/libsane-kyocera.so.1" -ef "$root$sane/libsane-kyocera.so.1.3.1" ]
    [ "$root$sane/libsane-kyocera_wc3.so.1" -ef "$root$sane/libsane-kyocera_wc3.so.1.0.2" ]
    [ ! -e "$root$rules/40-scanner-permissions.rules" ]
    grep -F 'ATTR{idVendor}=="0482"' "$root/lib/udev/rules.d/60-kyocera-sane.rules"
}

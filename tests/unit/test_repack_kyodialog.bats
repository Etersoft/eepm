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

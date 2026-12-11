#!/usr/bin/env bats

load helpers

@test "Onyx branding selects APM and classic ALT selects APT" {
    mkdir -p "$BATS_TEST_TMPDIR/etc"
    cat > "$BATS_TEST_TMPDIR/etc/os-release" <<'EOF'
NAME="ALT Atomic Onyx"
ID=org.alt_atomic.Onyx
ID_LIKE="alt-atomic altlinux"
VERSION_ID=20261025
ALT_BRANCH_ID=sisyphus
EOF
    run env ROOTDIR="$BATS_TEST_TMPDIR" "$EPM_DIR/bin/distr_info" -g
    [ "$status" -eq 0 ]
    [ "$output" = "apm-rpm" ]

    printf 'NAME=ALT\nID=altlinux\nVERSION_ID=20261025\n' > "$BATS_TEST_TMPDIR/etc/os-release"
    run env ROOTDIR="$BATS_TEST_TMPDIR" "$EPM_DIR/bin/distr_info" -g
    [ "$status" -eq 0 ]
    [ "$output" = "apt-rpm" ]
}

@test "APM installs names and simulates local RPMs through the same backend" {
    source "$EPM_DIR/bin/epm-sh-functions"
    source "$EPM_DIR/bin/epm-sh-apm"
    sudocmd() { printf '%s\n' "$*"; }
    FULLDISTRNAME="ALT Atomic Onyx"
    non_interactive=1
    dryrun=1
    run epm_apm_stage_files /example.rpm
    [ "$status" -eq 0 ]
    [ "$output" = "apm system install --simulate --yes -- /example.rpm" ]
}

@test "APM recipe pins exact releases and changes when a staged package is removed" {
    command -v rpmbuild >/dev/null || skip "rpmbuild is required"
    command -v genbasedir >/dev/null || skip "genbasedir is required"
    python3 -I -c 'import ruamel.yaml' || skip "ruamel.yaml is required"

    local topdir="$BATS_TEST_TMPDIR/rpmbuild"
    mkdir -p "$topdir/RPMS" "$topdir/BUILD" "$BATS_TEST_TMPDIR/apm"
    rpmbuild -bb --quiet --buildroot "$topdir/BUILDROOT" --define "_topdir $topdir" \
        --define "pkgversion 1.0" "$BATS_TEST_DIRNAME/../fixtures/repo-update-test.spec"
    run python3 -I - "$EPM_DIR" "$BATS_TEST_TMPDIR" <<'PY'
from pathlib import Path
import runpy
import sys
from ruamel.yaml import YAML

checkout, temporary = map(Path, sys.argv[1:])
module = runpy.run_path(checkout / "bin/epm-apm-image")
yaml = YAML()
config_dir = temporary / "apm"
image_path = config_dir / "image.yml"
image_path.write_text("# Keep my comment\nimage: example.org/base:latest\nmodules:\n- name: Keep me\n  type: shell\n  body:\n    command: 'true'\n")
file, = (temporary / "rpmbuild/RPMS").rglob("*.rpm")

module["stage"](config_dir, checkout / "bin/epm", [file])
config = yaml.load(image_path.read_text())
assert "# Keep my comment" in image_path.read_text()
assert config["modules"][0]["name"] == "Keep me"
include = module["find_include"](config)
resources = config_dir / "resources"
old_repo, selectors = module["load_recipe"](resources, include)
assert selectors == {"eepm-repo-update-test": "eepm-repo-update-test=1.0-1"}
assert list(old_repo.glob("noarch/base/pkglist.addon*"))
module["stage"](config_dir, checkout / "bin/epm", [file])
assert yaml.load(image_path.read_text()) == config

module["remove"](config_dir, ["eepm-repo-update-test"], simulate=True, yes=True)
assert yaml.load(image_path.read_text()) == config
module["remove"](config_dir, ["eepm-repo-update-test"], simulate=False, yes=True)
updated = yaml.load(image_path.read_text())
assert updated["modules"][0] == config["modules"][0]
assert module["find_include"](updated) != include
assert module["load_recipe"](resources, module["find_include"](updated)) == (None, {})
assert list(old_repo.glob("noarch/RPMS.addon/*.rpm"))
PY
    [ "$status" -eq 0 ]
}

#!/usr/bin/env bats

setup() {
    cp "$BATS_TEST_DIRNAME/../../play.d/nagstamon.sh" "$BATS_TEST_TMPDIR/"
    cat > "$BATS_TEST_TMPDIR/common.sh" <<'STUB'
get_github_url() {
    echo "$1 $2"
}
install_pkgurl() {
    echo "$PKGURL"
}
STUB
}

@test "nagstamon selects the architecture-independent DEB from stable releases" {
    run sh "$BATS_TEST_TMPDIR/nagstamon.sh" --run '*'
    [ "$status" -eq 0 ]
    [ "$output" = 'https://github.com/HenriWahl/Nagstamon nagstamon_*_all.deb' ]
}

@test "nagstamon resolves pinned versions directly with a v-prefixed tag" {
    run sh "$BATS_TEST_TMPDIR/nagstamon.sh" --run 3.18.2
    [ "$status" -eq 0 ]
    [ "$output" = 'https://github.com/HenriWahl/Nagstamon/releases/download/v3.18.2/nagstamon_3.18.2_all.deb' ]
}

#!/usr/bin/env bats

setup() {
    cd "$BATS_TEST_TMPDIR"
    mkdir recipes
    ln -s "$BATS_TEST_DIRNAME"/../../play.d/{common,common-outformat,openide}.sh recipes/
    export PATH="$PWD:$PATH" SYSTEMARCH=x86_64 EPM_OPTIONS="--latest --print-url"
    export JSON_TOOL="$BATS_TEST_DIRNAME/../../bin/tools_json"
    cat > epm <<'STUB'
#!/bin/sh
case "$*" in
    "print info -a") echo "$SYSTEMARCH" ;;
    "--quiet tool eget -q -O- https://openide.ru/download-eap/_payload.json")
        echo request >> payload-requests
        cat payload ;;
    "--inscript --quiet tool json -b") sh "$JSON_TOOL" -b ;;
    "tool eget -q -O- https://download.openide.ru/?marker=0") exit 1 ;;
    "tool eget -q -O- https://download.openide.ru/") cat bucket ;;
    *) exit 1 ;;
esac
STUB
    chmod +x epm
}

@test "openIDE reads the architecture-specific EAP URL from a single Nuxt payload" {
    cat > payload <<'EOF'
[{},{"linux_tar_gz":2,"linux_aarch64_tar_gz":3},"https://download.openide.ru/7/openIDE-7-eap.tar.gz","https://download.openide.ru/7/openIDE-7-eap-aarch64.tar.gz"]
EOF
    run env SYSTEMARCH=aarch64 sh recipes/openide.sh --run eap
    [ "$status" -eq 0 ]
    [ "${lines[-1]}" = "https://download.openide.ru/7/openIDE-7-eap-aarch64.tar.gz" ]
    [ "$(wc -l < payload-requests)" -eq 1 ]
}

@test "openIDE falls back to the root index if the EAP payload is empty and the marker request fails" {
    echo '[{"data":1},[]]' > payload
    cat > bucket <<'EOF'
<Key>253.9/openIDE-253.9-eap.tar.gz</Key><Key>253.10/openIDE-253.10-eap.tar.gz</Key>
<Key>263.1/openIDE-263.1.tar.gz</Key><Key>253.11/openIDE-253.11-eap-aarch64.tar.gz</Key>
EOF
    run sh recipes/openide.sh --run eap
    [ "$status" -eq 0 ]
    [ "${lines[-1]}" = "https://download.openide.ru/253.10/openIDE-253.10-eap.tar.gz" ]
    run env SYSTEMARCH=aarch64 sh recipes/openide.sh --run eap
    [ "$status" -eq 0 ]
    [ "${lines[-1]}" = "https://download.openide.ru/253.11/openIDE-253.11-eap-aarch64.tar.gz" ]
}

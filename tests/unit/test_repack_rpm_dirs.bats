#!/usr/bin/env bats

@test "RPM repack restores vendor directory modes after filtering the file list" {
    local recipe="$BATS_TEST_DIRNAME/../../repack.d/generic-post.sh"
    cd "$BATS_TEST_TMPDIR"
    mkdir root
    touch root/.eepm_stop_libs_requires
    cat > rpm <<'EOF'
#!/bin/sh
cat <<'MODES'
40750 /opt
40750 /opt/app
41770 /opt/app/shared data
40500 /opt/app/read-only
40755 /opt/app/default
40700 /opt/app/override
100644 /opt/app/file
MODES
EOF
    chmod +x rpm
    cat > package.spec <<'EOF'
%files
%defattr(-,root,root,755)
%dir /opt
%dir /opt/app
%dir "/opt/app/shared data"
%dir "/opt/app/read-only/"
%dir /opt/app/default
%dir /opt/app/new
%attr(0750,root,root) %dir /opt/app/override
"/opt/app/file"
EOF
    run env PATH="$PWD:$PATH" sh "$recipe" "$PWD/root" "$PWD/package.spec" app app.rpm
    [ "$status" -eq 0 ]
    sed '/^$/d' package.spec > actual
    diff -u - actual <<'EOF'
%files
%defattr(-,root,root,755)
%attr(0750,-,-) %dir /opt/app
%attr(1770,-,-) %dir "/opt/app/shared data"
%attr(0500,-,-) %dir "/opt/app/read-only/"
%dir /opt/app/default
%dir /opt/app/new
%attr(0750,root,root) %dir /opt/app/override
"/opt/app/file"
EOF
}

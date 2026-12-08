#!/bin/sh -x

# It will be run with two args: buildroot spec
BUILDROOT="$1"
SPEC="$2"

. $(dirname $0)/common.sh

# keep upstream paths: docs and the config refer to /opt/gitflic
GFDIR=/opt/gitflic

# The vendor postinst (stripped by repack) extracts the jar from gitflic.tar.
# The jar has user.sig xattr in the tar (not kept by rpm, not checked by the app,
# the zip release has a plain jar too).
archive="$BUILDROOT$GFDIR/bin/gitflic.tar"
[ -f "$archive" ] || fatal "Missing $GFDIR/bin/gitflic.tar"
jar_name="$(a='' tar -tf "$archive" | awk '/\.jar$/ { print; exit }')"
case "$jar_name" in
    "" | */*)
        fatal "Invalid jar name '$jar_name' in $archive"
        ;;
esac
a='' tar -xf "$archive" -C "$BUILDROOT$GFDIR/bin" "$jar_name" || fatal
move_file $GFDIR/bin/$jar_name $GFDIR/bin/gitflic.jar
remove_file $GFDIR/bin/gitflic.tar

mark_config_noreplace /etc/gitflic/application.properties

move_file /etc/systemd/system/gitflic-server.service /usr/lib/systemd/system/gitflic-server.service
remove_dir /etc/systemd
# database and redis can be on the same host
subst 's|^After=network.target$|After=network.target postgresql.service redis.service valkey.service|' $BUILDROOT/usr/lib/systemd/system/gitflic-server.service
subst 's|^RestartSec=30$|&\nLimitNOFILE=65536|' $BUILDROOT/usr/lib/systemd/system/gitflic-server.service

# The vendor postinst creates gitflic user and group and the working directories
cat <<EOF | create_file /usr/lib/sysusers.d/gitflic-server.conf
g gitflic -
u gitflic -:gitflic "GitFlic server" /var/gitflic /sbin/nologin
EOF

# the config contains passwords
cat <<EOF | create_file /usr/lib/tmpfiles.d/gitflic-server.conf
d $GFDIR/cert 0750 gitflic gitflic -
d /var/gitflic 0750 gitflic gitflic -
d /var/gitflic/repo 0750 gitflic gitflic -
d /var/gitflic/img 0750 gitflic gitflic -
d /var/gitflic/cicd 0750 gitflic gitflic -
d /var/gitflic/registry 0750 gitflic gitflic -
d /var/gitflic/releases 0750 gitflic gitflic -
d /var/log/gitflic 0750 gitflic gitflic -
d /var/log/gitflic/audit 0750 gitflic gitflic -
z /etc/gitflic/application.properties 0640 root gitflic -
EOF

case "$(epm print info -p)" in
    deb)
        add_requires java17-runtime-headless
        ;;
    *)
        add_requires 'jre-headless >= 17'
        ;;
esac

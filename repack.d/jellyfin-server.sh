#!/bin/sh -x

# It will be run with two args: buildroot spec
BUILDROOT="$1"
SPEC="$2"

. $(dirname $0)/common.sh

move_to_opt /usr/lib64/jellyfin

#wrong link; remake
remove_file /opt/jellyfin-server/jellyfin-web

ln -s ../jellyfin-web $BUILDROOT/$PRODUCTDIR/jellyfin-web

pack_file $PRODUCTDIR/jellyfin-web

# Set webdir to /opt/jellyfin-web
subst 's|JELLYFIN_WEB_OPT="--webdir=/usr/share/jellyfin-web"|JELLYFIN_WEB_OPT="--webdir=/opt/jellyfin-web"|' $BUILDROOT/etc/sysconfig/jellyfin

# /etc/sudoers.d/jellyfin-sudoers:4:95: duplicate Cmnd_Alias "STOPSERVER_SYSTEMD", previously defined at /etc/sudoers.d/jellyfin-sudoers:4:12
# Cmnd_Alias STOPSERVER_SYSTEMD = /usr/bin/systemctl stop jellyfin, /bin/systemctl stop jellyfin
# Remove sudoers file - switching to Polkit
remove_file /etc/sudoers.d/jellyfin-sudoers

# Create Polkit rule allowing jellyfin user to manage jellyfin.service
cat <<EOF |create_file /usr/share/polkit-1/rules.d/50.jellyfin-manage-jellyfin.rules
polkit.addRule(function(action, subject) {
    if (
        action.id == "org.freedesktop.systemd1.manage-units" &&
        action.lookup("unit") == "jellyfin.service" &&
        subject.user == "jellyfin"
    ) {
        return polkit.Result.YES;
    }
});
EOF

# This is required for ALT systems
if [ "$(epm print info -s)" = "alt" ]; then
    echo DOTNET_ROOT=/usr/lib64/dotnet >> $BUILDROOT/etc/sysconfig/jellyfin
fi

# Jellyfin can't find logging.default.json because of wrong name in the package
move_file /etc/jellyfin/logging.json /etc/jellyfin/logging.default.json

# Jellyfin needs separate writable directories for configuration and data.
cat <<EOF | create_file /usr/lib/tmpfiles.d/jellyfin.conf
d /etc/jellyfin 0750 jellyfin jellyfin -
d /var/lib/jellyfin 0755 jellyfin jellyfin -
d /var/cache/jellyfin 0755 jellyfin jellyfin - 
d /var/log/jellyfin 0755 jellyfin jellyfin - 
EOF

tfm="$(get_json_value "$BUILDROOT$PRODUCTDIR/jellyfin.runtimeconfig.json" '["runtimeOptions","tfm"]')" || fatal
runtime="${tfm#net}"
[ -n "$runtime" ] || fatal 'Cannot determine the .NET runtime required by Jellyfin'
if [ "$(epm print info -s)" = alt ] ; then
    add_requires "dotnet-aspnetcore-runtime-$runtime" "dotnet-runtime-$runtime"
else
    add_requires "aspnetcore-runtime-$runtime" "dotnet-runtime-$runtime"
fi
add_unirequires /usr/bin/ffmpeg /usr/bin/ffprobe

# Older EPM packages stored settings alongside the database.
cat <<'EOF' | create_exec_file /usr/bin/jellyfin
#!/bin/sh -e
if [ "$JELLYFIN_CONFIG_DIR" = /etc/jellyfin ] && [ "$JELLYFIN_DATA_DIR" = /var/lib/jellyfin ] &&
    [ "$(id -un)" = jellyfin ] ; then
    # A failed 10.11 start can leave config markers in both directories.
    # Jellyfin refuses to use the data directory until the old marker is gone.
    marker="$JELLYFIN_DATA_DIR/.jellyfin-config"
    if [ -f "$JELLYFIN_DATA_DIR/system.xml" ] &&
        { [ ! -e "$JELLYFIN_CONFIG_DIR/.jellyfin-config" ] || [ -f "$marker" ]; } ; then
        for file in "$JELLYFIN_DATA_DIR"/*.xml "$JELLYFIN_DATA_DIR"/logging.json ; do
            [ -f "$file" ] && [ ! -L "$file" ] || continue
            dest="$JELLYFIN_CONFIG_DIR/${file##*/}"
            [ ! -e "$dest" ] && [ ! -L "$dest" ] || continue
            cp -p "$file" "$dest"
        done
    fi
    if [ -f "$marker" ] && [ ! -L "$marker" ] && [ ! -s "$marker" ] ; then
        rm -f "$marker"
    fi
fi
exec /opt/jellyfin-server/jellyfin "$@"
EOF

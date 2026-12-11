#!/bin/sh -x
# It will run with two args: buildroot spec
BUILDROOT="$1"
SPEC="$2"

. $(dirname $0)/common.sh

# The upstream post-install script creates this configuration from a template.
config=/opt/guardant/grdcontrol/grdcontrold.properties
if [ ! -e "$BUILDROOT$config" ] && [ -f "$BUILDROOT/opt/guardant/grdcontrol/defaults/grdcontrold.properties.default" ] ; then
    subst '/^%ghost .*grdcontrold\.properties"\?$/d' "$SPEC"
    install_file /opt/guardant/grdcontrol/defaults/grdcontrold.properties.default "$config" || fatal
    mark_config_noreplace "$config"
fi

install_file /opt/guardant/grdcontrol/grdcontrol.service /etc/systemd/system/grdcontrol.service
install_file /opt/guardant/grdcontrol/95-grdnt.rules /etc/udev/rules.d/95-grdnt.rules

add_bin_link_command license_wizard /opt/guardant/grdcontrol/license_wizard



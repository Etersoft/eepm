#!/bin/sh -x

# It will be run with two args: buildroot spec
BUILDROOT="$1"
SPEC="$2"

VERSION=$(grep "^Version:" $SPEC | sed -e "s|Version: ||")

case "$VERSION" in
    5* ) MAJORVERSION="5" ;;
    9*)  MAJORVERSION=$VERSION ;;
esac

PRODUCT=kyodialog
PRODUCTCUR=$PRODUCT$MAJORVERSION

. $(dirname $0)/common.sh

case "$VERSION" in
    5* )
        # rename to kyodialog-phase5 to distinguish from Phase 9
        subst "s|^Name:.*|Name: kyodialog-phase5|" $SPEC
        add_conflicts kyodialog
        ;;
    9*)
        add_conflicts kyodialog-phase5
        ;;
esac

# Qt5 dependencies (system Qt, not bundled)
add_unirequires libQt5Core.so.5 libQt5DBus.so.5 libQt5Gui.so.5 libQt5Network.so.5 libQt5Widgets.so.5

datadir=/usr/share/kyocera$MAJORVERSION
prefilter="$BUILDROOT/usr/lib/cups/filter/kyofilter_pre_H"
if [ -f "$prefilter" ] && grep -q '^from PyPDF3 import ' "$prefilter" ; then
    # Upstream installs PyPDF3 in a post-install script. Keep it private to the filter.
    bundle="$datadir/Python/PyPDF3-1.0.6"
    [ -f "$BUILDROOT$bundle/PyPDF3/__init__.py" ] || fatal "Missing bundled PyPDF3 in $bundle"
    move_dir "$bundle/PyPDF3/" "$datadir/PyPDF3/"
    subst 's/b_("\\c")/b_(r"\\c")/' "$BUILDROOT$datadir/PyPDF3/generic.py" || fatal
    pack_dir "$datadir/PyPDF3"
    install_file "$bundle/LICENSE" "$datadir/PyPDF3/LICENSE" || fatal
    subst "/^from PyPDF3 import /i sys.path.insert(0, '$datadir')" "$prefilter"
    subst 's/^import pkg_resources$/from packaging.version import parse/; s/pkg_resources\.parse_version(/parse(/g' "$prefilter"
    filter_from_requires "python3(PyPDF3)"
    if [ "$(epm print info -s)" = "alt" ] ; then
        add_requires 'python3(reportlab)' 'python3(packaging)'
    else
        add_directrequires python3-reportlab python3-packaging
    fi
fi
remove_dir "$datadir/Python"

# PRIMARY_PPD_DIRECTORY=/usr/share/ppd/kyocera/
fromppd="/usr/share/kyocera$MAJORVERSION/ppd$MAJORVERSION"
mkdir -p $BUILDROOT/usr/share/ppd/
mv $BUILDROOT$fromppd $BUILDROOT/usr/share/ppd/kyocera
subst "s|$fromppd|/usr/share/ppd/kyocera|" $SPEC
pack_dir /usr/share/ppd/kyocera
#remove_dir $fromppd
#pack_file /usr/share/ppd/kyocera

# cups-driverd scans both /usr/share/cups/model and /usr/share/ppd, no symlink needed

cat <<EOF |create_file /usr/share/applications/$PRODUCTCUR.desktop
[Desktop Entry]
Type=Application
Name=Kyocera Print Panel
Exec=$PRODUCTCUR
Icon=$PRODUCTCUR
Comment=Kyocera Print Panel
Terminal=false
Categories=Qt;Printing;HardwareSettings;Settings
EOF

# 9.3 appicon_H.png; 5.0 appicon_F.png 
install_file "/usr/share/kyocera$MAJORVERSION/appicon_H.png" "/usr/share/pixmaps/$PRODUCTCUR.png" || install_file "/usr/share/kyocera$MAJORVERSION/appicon_F.png" "/usr/share/pixmaps/$PRODUCTCUR.png" 

#!/bin/sh -x

# It will be run with two args: buildroot spec
BUILDROOT="$1"
SPEC="$2"

VERSION=$(awk '/^Version:/ {print $2; exit}' "$SPEC")

case "$VERSION" in
    5* ) MAJORVERSION="5" ;;
    9*|10*)  MAJORVERSION=$VERSION ;;
esac

PRODUCT=kyodialog
PRODUCTCUR=$PRODUCT$MAJORVERSION

. $(dirname $0)/common.sh

case "$VERSION" in
    5* )
        # rename to kyodialog-phase5 to distinguish from later phases
        subst "s|^Name:.*|Name: kyodialog-phase5|" $SPEC
        add_conflicts kyodialog
        ;;
    9*|10*)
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

fromppd="$datadir/ppd$MAJORVERSION"
mkdir -p "$BUILDROOT/usr/share/ppd" || exit 1
mv "$BUILDROOT$fromppd" "$BUILDROOT/usr/share/ppd/kyocera" || exit 1
subst "s|$fromppd|/usr/share/ppd/kyocera|" "$SPEC"
pack_dir /usr/share/ppd/kyocera

case "$VERSION" in
    10*)
        if [ "$(epm print info -s)" = "alt" ] ; then
            add_requires 'python3(pypdf)' 'python3(reportlab)' cups-filters
        else
            add_directrequires python3-pypdf python3-reportlab cups-filters
        fi

        # Keep the vendor paths and the CUPS model directory pointing at the same PPDs.
        chmod 0755 "$BUILDROOT$datadir" || exit 1
        ln -s ../ppd/kyocera "$BUILDROOT$fromppd" || exit 1
        pack_file "$fromppd"
        ln -s "kyocera$MAJORVERSION" "$BUILDROOT/usr/share/kyocera" || exit 1
        pack_file /usr/share/kyocera
        mkdir -p "$BUILDROOT/usr/share/cups/model" || exit 1
        ln -s ../../ppd/kyocera "$BUILDROOT/usr/share/cups/model/kyocera" || exit 1
        pack_file /usr/share/cups/model/kyocera
        ;;
esac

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

icon="/usr/share/pixmaps/$PRODUCTCUR.png"
case "$VERSION" in
    10*) install_file "$datadir/appicon_X.png" "$icon" ;;
    *) install_file "$datadir/appicon_H.png" "$icon" || install_file "$datadir/appicon_F.png" "$icon" ;;
esac

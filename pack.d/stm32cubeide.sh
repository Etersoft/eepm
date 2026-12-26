#!/bin/sh

# Install STM32CubeIDE from the public ST update site (Eclipse p2 repository)
# with p2 director from Eclipse Platform ($TAR), as the IDE itself does on update.

TAR="$1"
RETURNTARNAME="$2"
VERSION="$3"

. $(dirname $0)/common.sh

[ -n "$VERSION" ] || fatal "Missing STM32CubeIDE version"

SITEURL="https://sw-center.st.com/stm32cubeide"
REPOURL="$SITEURL/updatesite1/$VERSION"
WORKDIR="$(pwd)"
PRODUCTDIR="opt/$PRODUCT"

mkdir -p director jre || fatal
erc -C director unpack "$TAR" || fatal
launcher="$(ls director/eclipse/plugins/org.eclipse.equinox.launcher_*.jar director/plugins/org.eclipse.equinox.launcher_*.jar 2>/dev/null | head -n1)"
[ -n "$launcher" ] || fatal "Can't find Equinox launcher in $TAR"

# run director with JRE from the same update site, don't require Java in the system
eget -O artifacts.xml.xz "$REPOURL/artifacts.xml.xz" || fatal "Can't get STM32CubeIDE $VERSION artifacts list"
jrename=com.st.stm32cube.ide.jre.linux64
jrever="$(a='' xz -dc artifacts.xml.xz | grep -o "id='$jrename' version='[^']*'" | head -n1 | cut -d"'" -f4)"
[ -n "$jrever" ] || fatal "Can't get $jrename version"
eget -O jre.zip "$REPOURL/plugins/${jrename}_$jrever.jar" || fatal "Can't download JRE"
erc -C jre unpack jre.zip || fatal
JAVA="$(find "$WORKDIR/jre" -path '*/bin/java' | head -n1)"
[ -n "$JAVA" ] || fatal "Can't find java in $jrename"
chmod -R u+rwX jre
chmod a+x "$(dirname "$JAVA")"/* "$(dirname "$JAVA")"/../lib/jspawnhelper

"$JAVA" -Duser.home="$WORKDIR/p2home" -jar "$launcher" -nosplash -consoleLog \
    -configuration "$WORKDIR/p2home/configuration" -data "$WORKDIR/p2home/workspace" \
    -application org.eclipse.equinox.p2.director \
    -repository "$REPOURL,$SITEURL/eclipse" \
    -installIU "com.st.stm32cube.ide.mcu.rcp.product/$VERSION" \
    -destination "$WORKDIR/$PRODUCTDIR" -profile STM32CubeIDE \
    -profileProperties org.eclipse.update.install.features=true \
    -p2.os linux -p2.ws gtk -p2.arch x86_64 -roaming || fatal "Can't install STM32CubeIDE $VERSION from $REPOURL"
[ -x "$PRODUCTDIR/stm32cubeide" ] || fatal "There is no stm32cubeide launcher after install"

rm -rf director jre p2home jre.zip artifacts.xml.xz

# drop the download caches and the build path saved by p2
P2ENGINE="$PRODUCTDIR/p2/org.eclipse.equinox.p2.engine"
rm -rf "$PRODUCTDIR/p2/org.eclipse.equinox.p2.repository/cache"
sed -i -e '/^repositories\/file\\:/d' "$P2ENGINE/.settings/org.eclipse.equinox.p2.artifact.repository.prefs" || fatal
profile="$(ls "$P2ENGINE"/profileRegistry/STM32CubeIDE.profile/*.profile.gz | sort | tail -n1)"
[ -n "$profile" ] || fatal "Can't find p2 profile"
a='' gzip -dc "$profile" | sed -e "s|$WORKDIR/$PRODUCTDIR|/$PRODUCTDIR|g" >profile.xml
[ -s profile.xml ] || fatal "Can't read p2 profile"
rm -f "$P2ENGINE"/profileRegistry/STM32CubeIDE.profile/*.profile.gz
a='' gzip -c profile.xml >"$profile" || fatal
rm -f profile.xml

# JNA and J-Link ship native libraries for other platforms, which give unsatisfiable requires
find "$PRODUCTDIR"/plugins/com.sun.jna_*/com/sun/jna -mindepth 1 -maxdepth 1 -type d -name '*-*' ! -name 'linux-x86-64' -exec rm -r {} +
rm -rf "$PRODUCTDIR"/plugins/com.st.stm32cube.ide.mcu.externaltools.jlink.linux64_*/tools/bin/x86
rm -f "$PRODUCTDIR"/plugins/com.st.stm32cube.ide.mcu.externaltools.jlink.linux64_*/tools/bin/libjlinkarm_x86.so*

chmod -R a+rX,go-w "$PRODUCTDIR" || fatal

# ST runs the IDE via XWayland too (see stm32cubeide_wayland in the official installer)
mkdir -p usr/bin || fatal
cat <<EOF >usr/bin/$PRODUCT
#!/bin/sh
export GDK_BACKEND="\${GDK_BACKEND:-x11}"
exec /$PRODUCTDIR/stm32cubeide "\$@"
EOF
chmod 0755 usr/bin/$PRODUCT || fatal

mkdir icons || fatal
# erc does not recognize .jar on some systems
cp "$PRODUCTDIR"/plugins/com.st.stm32cube.ide.mcu.rcp_*.jar icons.zip || fatal
erc -C icons unpack icons.zip || fatal
for i in 16 32 48 64 128 256 ; do
    icon="$(find icons -name "STM32CubeIDE_icon_${i}px.png" | head -n1)"
    [ -n "$icon" ] || continue
    install_file "$icon" "usr/share/icons/hicolor/${i}x$i/apps/$PRODUCT.png" || fatal
done
rm -rf icons icons.zip

cat <<EOF | create_file usr/share/applications/$PRODUCT.desktop
[Desktop Entry]
Type=Application
Name=STM32CubeIDE
Comment=Integrated development environment for STM32
Comment[ru]=Среда разработки для микроконтроллеров STM32
Exec=$PRODUCT %F
Icon=$PRODUCT
Terminal=false
Categories=Development;IDE;Electronics;
StartupNotify=true
StartupWMClass=STM32CubeIDE
EOF

# Vendor rules (in stlink-gdb-server and jlink plugins) give access to everyone, use uaccess instead
cat <<'EOF' | create_file usr/lib/udev/rules.d/70-stm32cubeide.rules
# ST-LINK/V1, V2, V2-1, V3 and STM32 bootloader (DFU)
SUBSYSTEMS=="usb", ATTRS{idVendor}=="0483", ATTRS{idProduct}=="3744|3748|374a|374b|374d|374e|374f|3752|3753|3754|3755|3757|df11", MODE="0660", TAG+="uaccess", ENV{ID_MM_DEVICE_IGNORE}="1"
# SEGGER J-Link
SUBSYSTEMS=="usb", ATTRS{idVendor}=="1366", MODE="0660", TAG+="uaccess", ENV{ID_MM_DEVICE_IGNORE}="1"
EOF

PKGNAME="$PRODUCT-$VERSION"

erc pack "$PKGNAME.tar" opt usr || fatal

cat <<EOF >"$PKGNAME.tar.eepm.yaml"
name: $PRODUCT
version: $VERSION
group: Development/Tools
license: SLA0048
url: https://www.st.com/en/development-tools/stm32cubeide.html
summary: Integrated development environment for STM32
description: STM32CubeIDE is an Eclipse based IDE for STM32 microcontrollers with GCC toolchain, GDB, ST-LINK GDB server and OpenOCD.
EOF

return_tar "$PKGNAME.tar"

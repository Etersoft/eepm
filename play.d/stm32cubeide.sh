#!/bin/sh

PKGNAME=stm32cubeide
SUPPORTEDARCHES="x86_64"
VERSION="$2"
DESCRIPTION="STM32CubeIDE - integrated development environment for STM32"
DESCRIPTION_ru="STM32CubeIDE — среда разработки для микроконтроллеров STM32"
URL="https://www.st.com/en/development-tools/stm32cubeide.html"
TIPS="By installing STM32CubeIDE you accept the ST license agreement SLA0048: https://www.st.com/resource/en/license_agreement/dm00218346.pdf
STM32CubeMX is not a part of STM32CubeIDE since 2.0.0, install it separately."

. $(dirname $0)/common.sh

# The installer on the ST site needs a login, so use the public update site (Eclipse p2 repository)
if [ "$VERSION" = "*" ] ; then
    VERSION="$(fetch_url "https://sw-center.st.com/stm32cubeide/updatesite1/compositeContent.xml" | grep -o 'location=.[0-9][0-9.]*' | sed -e 's|.*[^0-9.]||' | sort -V | tail -n1)"
    [ -n "$VERSION" ] || fatal "Can't get the latest STM32CubeIDE version"
fi

# Eclipse Platform is used only to run p2 director, STM32CubeIDE is downloaded in pack.d/stm32cubeide.sh
PKGURL="https://archive.eclipse.org/eclipse/downloads/drops4/R-4.38-202512010920/eclipse-platform-4.38-linux-gtk-x86_64.tar.gz"

install_pack_pkgurl "$VERSION"

#!/bin/sh

PKGNAME=trainchineseDesktop
SUPPORTEDARCHES="i586 i686 x86_64"
VERSION="$2"
DESCRIPTION="TrainChinese - Chinese learning application (archived Linux version)"
DESCRIPTION_ru="TrainChinese - приложение для изучения китайского языка (архивная версия для Linux)"
URL="https://www.trainchinese.com/v2/viewApps.php?tcLanguage=ru#PC"

. $(dirname $0)/common.sh

# The vendor's Linux download now returns an HTML notice with HTTP 200.
case "$VERSION" in
    '*'|1.0) ;;
    *) fatal 'Only TrainChinese 1.0 is available in the IPFS cache.' ;;
esac
if [ -z "$print_url" ] ; then
    [ -n "$ipfs" ] || fatal 'The vendor no longer offers the Linux installer. Try epm play --ipfs trainchinese.'
    info 'Using the archived TrainChinese 1.0 Linux installer from IPFS.'
fi

PKGURL="ipfs://QmNU4JxrdX5LsPXN7MzEDQF9bWnnhq4kXgqH1FFy4wAPkU?filename=trainchineseDesktop.deb"
install_pkgurl

#!/bin/sh

PKGNAME=wine
SUPPORTEDARCHES="x86_64 x86"
DESCRIPTION='Wine 32/64 from the repo'
DESCRIPTION_ru="Wine 32/64 из репозитория"
VERSION="$2"
TIPS="Run epm play wine=wine-vanilla to install wine-vanilla package"

MAIN=wine
#PKGCOMMON="wine-mono wine-gecko winetricks"
# wine-full and wine require needed versions of these common packages
PKGCOMMON=""

case "$VERSION" in
    ''|'*'|--only-i586) ;;
    *) MAIN="$VERSION" ;;
esac
VERSION=""

if [ "$MAIN" = "wine-etersoft" ] ; then
    PKGCOMMON="wine-etersoft-mono wine-etersoft-gecko wine-etersoft-winetricks"
    PKGNAMES="wine-etersoft"
    PKGNAMES32="wine32-etersoft"
fi

# FIXME: wrong epm
if [ "$1" = "--remove" ] ; then
    epm remove $(epm qp $MAIN-)
    epm remove $PKGCOMMON
    exit
fi

. $(dirname $0)/common.sh

vendor="$(epm print info -s)"
arch="$(epm print info -a)"

if [ "$vendor" != "alt" ] ; then
    # Устанавливаем wine
    epm install $MAIN || exit

    case $arch in
        x86_64)
            # for non wow64 packages
            if ! epm ql $MAIN | grep -q '/i386-windows/' ; then
                # Доставляем пропущенные модули (подпакеты) для установленных 64-битных
                epm prescription i586-fix
            fi
            ;;
        esac
    exit
fi


ONLY32=''
for arg in "$@" ; do
    [ "$arg" = "--only-i586" ] && ONLY32=1
done

if [ "$MAIN" != "wine-etersoft" ] ; then

# do some magic: if winetricks more than 20210206, we have new wine package naming
epm install winetricks || exit 1
WTVER="$(epm print version for package winetricks)"
if [ "$(epm print compare package version "$WTVER" "20210206")" = "1" ] ; then
    PKGNAMES="$MAIN-full $MAIN-common"
    PKGNAMES32="i586-$MAIN"
else
    # old naming scheme
    PKGNAMES="$MAIN lib$MAIN lib$MAIN-gl lib$MAIN-twain"
    PKGNAMES32="i586-$MAIN i586-lib$MAIN i586-lib$MAIN-gl i586-lib$MAIN-twain"
    echo "We recommend ask about more new wine from your vendor."
fi

fi

# zenity or kdialog
epm installed kdialog || epm assure zenity || epm assure kdialog


if [ "$arch" = "x86" ] ; then
    if [ "$MAIN" = "wine-etersoft" ] ; then
        PKGNAMES="$PKGNAMES32 $PKGCOMMON"
    else
        PKGNAMES="$PKGNAMES $PKGCOMMON"
    fi
    epm install $PKGNAMES || exit
    exit
fi

if [ "$arch" = "x86_64" ] && [ -n "$ONLY32" ] ; then
    PKGNAMES="$PKGNAMES32 $PKGCOMMON"
    epm install $PKGNAMES || exit
    # Доставляем пропущенные модули (подпакеты) для установленных 64-битных
    epm prescription i586-fix
    exit
fi

if [ "$arch" = "x86_64" ] ; then
    PKGNAMES="$PKGNAMES $PKGCOMMON"
    epm install $PKGNAMES || exit
    # for non wow64 packages install 32 bit part
    if epm ql $MAIN | grep -q "/i386-windows/" ; then
        echo "Run also epm play wine --only-i586 if you need support for 32 bit only wine prefixes."
    else
        epm install $PKGNAMES32 || exit
        # Доставляем пропущенные модули (подпакеты) для установленных 64-битных
        epm prescription i586-fix
    fi
    exit
fi

echo "Arch $arch is not yet supported" && exit 1

# TODO:
# epm policy $MAIN-gl 2>/dev/null >/dev/null || OLD wine packaging name scheme

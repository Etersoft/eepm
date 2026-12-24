#!/bin/sh

PKGNAME=devilutionx
SUPPORTEDARCHES="x86_64"
VERSION="$2"
DESCRIPTION='DevilutionX - Diablo and Hellfire for modern systems (game data from GOG or original CD required)'
DESCRIPTION_ru="DevilutionX - Diablo и Hellfire для современных систем (требуются игровые данные GOG или оригинальный компакт-диск)"
URL="https://github.com/diasurgical/DevilutionX"

. $(dirname $0)/common.sh

if [ "$VERSION" = "*" ] ; then
    PKGURL=$(get_github_url "$URL" "devilutionx-linux-x86_64.tar.xz")
else
    PKGURL="https://github.com/diasurgical/DevilutionX/releases/download/$VERSION/devilutionx-linux-x86_64.tar.xz"
fi

install_pack_pkgurl

echo
echo 'Note: DevilutionX requires game data: copy DIABDAT.MPQ (and hellfire.mpq, hfmonk.mpq, hfmusic.mpq, hfvoice.mpq for Hellfire) to ~/.local/share/diasurgical/devilutionx/'

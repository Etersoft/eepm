#!/bin/sh

PKGNAME=VintasoftWebTwainService
SUPPORTEDARCHES="x86_64"
VERSION="$2"
DESCRIPTION="Vintasoft Web TWAIN service (Linux edition)"
DESCRIPTION_ru="Служба Vintasoft Web TWAIN (редакция для Linux)"
URL="https://www.vintasoft.com/docs/vstwain-dotnet-web/Programming-Twain_Web-Vintasoft_Web_TWAIN_service_for_Linux.html"

. $(dirname $0)/common.sh

warn_version_is_not_supported

# rpm is more correct (see deb's postin script)
PKGURL=$(eget --list --latest "$URL" "VintasoftWebTwainService-*.rpm")

# TODO: just pack /etc/systemd/system/kestrel-VintasoftWebTwainService.service (created after /register)
epm install --scripts $PKGURL || exit

echo "Warning! This service scans your files (it was catched with long disk activity)!"

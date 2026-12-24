#!/bin/sh

PKGNAME=flameshot
SUPPORTEDARCHES="x86_64"
VERSION="$2"
RELEASE="$3"
DESCRIPTION="Powerful yet simple to use screenshot software"
DESCRIPTION_ru="Мощное и простое в использовании ПО для создания снимков экрана"
URL="https://github.com/flameshot-org/flameshot"

. $(dirname $0)/common.sh

if [ "$VERSION" = "*" ] ; then
    metadata="$(get_github_release_info "$URL" latest)" || fatal "Can't get the latest Flameshot release"
    VERSION="$(printf '%s\n' "$metadata" | parse_json_value '["tag_name"]' | sed 's/^v//')"
else
    metadata="$(fetch_url "https://api.github.com/repos/flameshot-org/flameshot/releases/tags/v$VERSION")" ||
        fatal "Can't get the Flameshot $VERSION release"
fi

[ -n "$VERSION" ] || fatal "Can't get the Flameshot version"
[ "$RELEASE" = "*" ] && RELEASE=1
assets="$(printf '%s\n' "$metadata" | __get_github_download_urls)"

pkgtype=$(epm print info -p)

case "$pkgtype" in
    rpm)
        PKGURL="$(printf '%s\n' "$assets" | grep -E "/flameshot-${VERSION}-[^/]+\.x86_64\.rpm\$" | head -n1)"
        variant="fedora-43-x86_64"
        [ "$(epm print info -e)" = "Fedora/44" ] && variant="fedora-44-x86_64"
        ;;
    *)
        pkgtype=deb
        debvariant="ubuntu-22.04"
        case "$(epm print info -s)" in
            debian)
                debvariant="debian-12"
                ;;
        esac
        asset="flameshot-${VERSION}-${RELEASE}.${debvariant}.amd64.deb"
        PKGURL="$(printf '%s\n' "$assets" | grep -F "/$asset" | grep '\.deb$' | head -n1)"
        case "$(epm print info -e)" in
            Debian/*) variant="debian-13-amd64" ;;
            Ubuntu/26.04*) variant="ubuntu-26.04-amd64" ;;
            *) variant="ubuntu-24.04-amd64" ;;
        esac
        ;;
esac

if [ -z "$PKGURL" ] ; then
    archive="$(printf '%s\n' "$assets" | grep -E "/flameshot-v[^/]+-artifact-$variant\.zip\$" | head -n1)"
    [ -n "$archive" ] || fatal "Can't find a Flameshot package for $variant"
    if [ -n "$print_url" ] ; then
        printf '%s\n' "$archive"
        exit
    fi
    case " $EPM_OPTIONS " in
        *" --download-only "*) eget "$archive"; exit ;;
    esac

    epm assure unzip || fatal
    cd_to_temp_dir
    eget -O flameshot.zip "$archive" || fatal "Can't download $archive"
    unzip -j flameshot.zip "*.$pkgtype" || fatal "Can't extract the Flameshot package"
    set -- *."$pkgtype"
    [ "$#" = 1 ] && [ -f "$1" ] || fatal "Expected one Flameshot $pkgtype in $archive"
    PKGURL="$PWD/$1"
fi

install_pkgurl

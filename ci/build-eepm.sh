#!/usr/bin/env bash
set -euo pipefail

# Build only the main package from the exact checkout tested by the child pipeline.
family=$1
version=$(awk '/^Version:/ {print $2; exit}' eepm.spec)
out="$PWD/ci-packages/$family"
build=$(mktemp -d)
mkdir -p "$out"
git -c safe.directory="$PWD" archive --prefix="eepm-$version/" HEAD -o "$build/eepm-$version.tar"

if [ "$family" = debian ]; then
    cd "$build"
    tar xf "eepm-$version.tar"
    cd "eepm-$version"
    # Both files still specify 3.58.0-1, independently of eepm.spec.
    sed -i "1s/(.*)/($version-1)/" debian/changelog
    sed -i "s/ version=.*/ version=$version-1/" debian/rules
    # install_common copies bin/epm before the epm target substitutes paths.
    DEB_BUILD_OPTIONS=parallel=1 dpkg-buildpackage -A -us -uc
    grep -Fxq 'SHAREDIR=/usr/share/eepm' debian/eepm/usr/bin/epm
    cp "../eepm_${version}-1_all.deb" "$out/eepm.deb"
    exit
fi

mkdir -p "$build"/{BUILD,RPMS,SPECS,SRPMS}
cp eepm.spec "$build/eepm.spec"
if [ "$family" = fedora ]; then
    # Translate ALT-specific macros for the default (bundled play) build.
    sed -i -e '/^%def_disable sepplay/d' \
           -e 's/^%if_disabled sepplay/%if 1/' -e 's/^%if_enabled sepplay/%if 0/' \
           -e 's/^%make_install /make /' -e 's/ bash termutils$/ bash ncurses/' \
           -e 's/%EVR/%{version}-%{release}/g' -e 's|%_man1dir|%{_mandir}/man1|g' \
           "$build/eepm.spec"
fi
rpmbuild -bb --define "_topdir $build" --define "_sourcedir $build" \
    --define '_allow_root_build 1' "$build/eepm.spec"
cp "$build"/RPMS/noarch/eepm-"$version"-*.noarch.rpm "$out/eepm.rpm"

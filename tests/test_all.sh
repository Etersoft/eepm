#!/bin/bash

EPMPKGFILE=/github/home/RPM/RPMS/noarch/eepm-3.*.rpm
# just a package
TESTPKG1=fakeroot
TESTPKG2=erc

fatal()
{
    exit 1
}

restore_epm()
{
	# in the far future: epm upgrade /usr/src/RPM/RPMS/noarch/*.rpm
	epm --auto install $EPMPKGFILE
}

set -e -x
set -o pipefail

bash "$(dirname "$0")/test_exclude_hold.sh"
bash "$(dirname "$0")/test_serv_show_command_only.sh"

# Removing erc also removes etersoft-build-utils. APT-RPM keeps its already
# installed dependencies marked as automatic even after an explicit install.
epm --auto install curl gettext
epm mark manual curl gettext

# Section 1: Basic info commands (never break the system)
epm --version
epm print info
epm --help | head || [ $? -eq 141 ]

# Section 2: Read-only repository queries
epm repo list
epm search bash | head || [ $? -eq 141 ]
epm info bash
epm show bash
epm policy bash
epm provides /bin/bash
epm requires bash | head || [ $? -eq 141 ]

# Section 3: Queries on installed packages
epmqf bash
epm ql eepm | head || [ $? -eq 141 ]
epm cl erc | head || [ $? -eq 141 ]
epm checkpkg eepm

# Section 4: Update cache (may fail on network issues)
epm update

# Section 5: Package modifications
epm --auto upgrade $EPMPKGFILE

epm --auto downgrade $EPMPKGFILE

for i in $TESTPKG1 $TESTPKG2 ; do
    #epm --auto remove $i
    epm --auto install $i
    epm --auto remove $i
done

epm --auto autoremove

epm --auto autoremove --direct

for cmd in curl gettext envsubst ; do
    command -v "$cmd"
done

epm --auto autoorphans

epm --auto upgrade

epm --auto upgrade eepm
restore_epm || :

epm --auto downgrade eepm
restore_epm || :

# stop upgrade (it is broken now)
exit 0

# Sisyphus -> p10
epm --auto --force --force-yes downgrade-release p10
restore_epm

# p10 -> p9
epm --auto --force --force-yes downgrade-release
restore_epm

# p9 -> p10
epm --auto --force --force-yes upgrade-release
restore_epm

# try upgrade again p10
epm --auto --force --force-yes upgrade-release
restore_epm

# p10 -> Sisyphus
epm --auto --force --force-yes upgrade-release Sisyphus
restore_epm


epm clean

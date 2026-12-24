#!/bin/sh

PKGNAME=veeam
SUPPORTEDARCHES="x86_64"
VERSION="$2"
DESCRIPTION="Veeam Agent for Linux from the official Veeam repository"
DESCRIPTION_ru="Veeam Agent для Linux из официального репозитория Veeam"
URL="https://www.veeam.com/linux-backup-free.html"

. $(dirname $0)/common.sh

# Veeam ships as several rpms (veeam, veeam-libs, blksnap, veeam-ueficert);
# allow repack to produce all of them.
export EEPM_INTERNAL_PKGNAME='veeam veeam-libs blksnap veeam-ueficert'

# NOTE: Veeam suspended operations in Russia in 2022, and repository.veeam.com
# answers HTTP 403 from Russian networks. From a RU egress the download/repo
# update fails with 403 — route repository.veeam.com through a foreign gateway
# (e.g. IGW "geo" mode) before running this.

# Snapshot module: modern kernels (>= 5.10) use 'blksnap' (built via DKMS);
# the legacy 'veeamsnap' module (kernels <= 5.18) is gone from the el9 repo.

# Veeam Agent 13 lives in a separate agent-13 repo (agent/ stays at 6.x)
REPOBASE="https://repository.veeam.com/backup/linux/agent-13/rpm/el"
KEYURL="https://repository.veeam.com/keys/RPM-E6FBD664"

# pick el8 / el9 repo branch by distro base version (default 9)
elver=9
[ "$(epm print info --base-version)" = "8" ] && elver=8

REPOURL="$REPOBASE/$elver/x86_64"

case "$(epm print info -g)" in
    dnf-*|yum-*)
        # native repo: works out of the box on RHEL/Rocky/Alma/CentOS/Oracle/
        # RedOS/ROSA/etc. blksnap builds via DKMS (needs dkms, gcc, kernel headers).
        epm repo addkey veeam "$REPOURL/" "$KEYURL" "Veeam Backup for GNU/Linux"
        epm install $PKGNAME blksnap
        ;;
    apt-rpm)
        # ALT: a foreign yum repo is rejected by apt (unknown vendor ID), so
        # fetch the packages directly from the el9 branch and install them.
        # blksnap is a DKMS source package, so it needs dkms + kernel headers
        # + gcc to build the module for the running ALT kernel.
        epm assure dkms
        epm assure gcc
        epm assure make
        epm assure perl

        # headers for the running kernel: 6.12.45-6.12-alt1 -> 6.12
        kflavour="$(uname -r)"
        kflavour="${kflavour#*-}"
        kflavour="${kflavour%-*}"
        epm install --skip-installed "kernel-headers-modules-$kflavour" || info 'Cannot install kernel headers for the running kernel'

        REPOURL="$REPOBASE/9/x86_64"
        if [ "$VERSION" = "*" ] ; then
            file="$(get_rpm_repo_latest_file "$REPOURL" 'veeam-[0-9][^/]*\.el9\.x86_64\.rpm')"
            [ -n "$file" ] || fatal "Can't get latest version of $PKGNAME from $REPOURL"
            VERSION="$(echo "$file" | sed -E 's/^veeam-(.*)-[0-9]+\.el9\.x86_64\.rpm$/\1/')"
        fi
        [ -n "$RELEASE" ] && [ "$RELEASE" != "*" ] || RELEASE="1"

        # native rpm install skips repack, so force it: repack.d/{veeam,blksnap}.sh
        # rewrite the RHEL-style Requires into ALT-resolvable soname Requires.
        epm repack --install \
            "$REPOURL/veeam-libs-$VERSION-$RELEASE.x86_64.rpm" \
            "$REPOURL/veeam-$VERSION-$RELEASE.el9.x86_64.rpm" \
            "$REPOURL/blksnap-$VERSION-$RELEASE.noarch.rpm" \
            "$REPOURL/veeam-ueficert-$VERSION-$RELEASE.noarch.rpm" || exit

        # blksnap-ueficert was renamed to veeam-ueficert in Veeam Agent 13
        epm installed blksnap-ueficert && epm remove blksnap-ueficert

        # repack strips package scripts, so the blksnap DKMS source is not
        # auto-registered: register and build it for the running kernel.
        esu dkms add -m blksnap -v "$VERSION" 2>/dev/null
        esu dkms install -m blksnap -v "$VERSION" -k "$(uname -r)" || \
            info 'blksnap module is not built for the running kernel: update the kernel (epm kernel update), reboot and run dkms autoinstall'
        ;;
    *)
        fatal "Unsupported package backend for $PKGNAME: $(epm print info -g). Ask application vendor for a support."
        ;;
esac

cat <<EOF

Note:
Veeam Agent is configured and run interactively by:
    # veeam

To manage the veeamservice systemd unit:
    # serv veeamservice on

If blksnap DKMS build failed, install the kernel headers for the running
kernel (kernel-headers-modules-...) and gcc, then rebuild with:
    # dkms autoinstall
EOF

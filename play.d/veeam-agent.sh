#!/bin/sh

PKGNAME=veeam
SUPPORTEDARCHES="x86_64"
VERSION="$2"
DESCRIPTION="Veeam Agent for Linux from the official Veeam repository"
DESCRIPTION_ru="Veeam Agent для Linux из официального репозитория Veeam"
URL="https://www.veeam.com/linux-backup-free.html"

. $(dirname $0)/common.sh

# NOTE: Veeam suspended operations in Russia in 2022, and repository.veeam.com
# answers HTTP 403 from Russian networks. From a RU egress the download/repo
# update fails with 403 — route repository.veeam.com through a foreign gateway
# (e.g. IGW "geo" mode) before running this.

# Snapshot module: modern kernels (>= 5.10) use 'blksnap' (built via DKMS);
# the legacy 'veeamsnap' module (kernels <= 5.18) is gone from the el9 repo.

# Veeam Agent 13 lives in a separate agent-13 repo (agent/ stays at 6.x)
REPOBASE="https://repository.veeam.com/backup/linux"
KEYURL="https://repository.veeam.com/keys/RPM-E6FBD664"

# pick el8 / el9 repo branch by distro base version (default 9)
elver=9
[ "$(epm print info --base-version)" = "8" ] && elver=8

REPOURL="$REPOBASE/agent-13/rpm/el/$elver/x86_64"

case "$(epm print info -g)" in
    dnf-*|dnf5-*|yum-*)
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

        # 6.12.45-6.12-alt1 needs kernel-headers-modules-6.12=6.12.45-alt1.
        kernel="$(uname -r)"
        kflavour="${kernel#*-}"
        kflavour="${kflavour%-*}"
        headers="kernel-headers-modules-$kflavour=${kernel%%-*}-${kernel##*-}"
        if [ ! -f "/lib/modules/$kernel/build/Makefile" ] ; then
            epm install "$headers" || info "Cannot install $headers from the configured repositories"
        fi

        case "$VERSION" in
            6.*)
                REPOURL="$REPOBASE/agent/rpm/el/9/x86_64"
                cert=blksnap-ueficert
                ;;
            *)
                REPOURL="$REPOBASE/agent-13/rpm/el/9/x86_64"
                cert=veeam-ueficert
                ;;
        esac
        export EEPM_INTERNAL_PKGNAME="veeam veeam-libs blksnap $cert"
        if [ "$VERSION" = "*" ] ; then
            file="$(get_rpm_repo_latest_file "$REPOURL" 'veeam-[0-9][^/]*\.el9\.x86_64\.rpm')"
            [ -n "$file" ] || fatal "Can't get latest version of $PKGNAME from $REPOURL"
            VERSION="$(echo "$file" | sed -E 's/^veeam-(.*)-[0-9]+\.el9\.x86_64\.rpm$/\1/')"
        fi
        # app-versions includes .el9, but only the main RPM uses it.
        RELEASE="${RELEASE%.el9}"
        [ -n "$RELEASE" ] && [ "$RELEASE" != "*" ] || RELEASE="1"

        # native rpm install skips repack, so force it: repack.d/{veeam,blksnap}.sh
        # rewrite the RHEL-style Requires into ALT-resolvable soname Requires.
        epm repack --install \
            "$REPOURL/veeam-libs-$VERSION-$RELEASE.x86_64.rpm" \
            "$REPOURL/veeam-$VERSION-$RELEASE.el9.x86_64.rpm" \
            "$REPOURL/blksnap-$VERSION-$RELEASE.noarch.rpm" \
            "$REPOURL/$cert-$VERSION-$RELEASE.noarch.rpm" || exit

        # blksnap-ueficert was renamed to veeam-ueficert in Veeam Agent 13
        [ "$cert" = "veeam-ueficert" ] && epm installed blksnap-ueficert && epm remove blksnap-ueficert

        # Restore veeam-libs %post for the bundled OpenSSL in Agent 13.
        for dir in /opt/veeam/veeamagentforlinux/openssl_fips_redistributable/* ; do
            [ -x "$dir/bin/openssl" ] || continue
            conf="$dir/ssl/openssl.cnf"
            grep -Fxq '[fips_sect]' "$conf" && continue
            section="$(esu "$dir/bin/openssl" fipsinstall -quiet -module "$dir/lib/ossl-modules/fips.so")" || fatal "Cannot initialize Veeam FIPS provider"
            printf '%s\n' "$section" | esu tee -a "$conf" >/dev/null || fatal "Cannot update $conf"
        done

        # repack strips package scripts, so the blksnap DKMS source is not
        # auto-registered: register and build it for the running kernel.
        esu dkms add -m blksnap -v "$VERSION" 2>/dev/null
        esu dkms install -m blksnap -v "$VERSION" -k "$kernel" || \
            info "Cannot build blksnap for $kernel. Check the DKMS build log. If headers are missing, update the kernel and reboot, or install $headers from the ALT archive. Then run dkms autoinstall."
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

EOF

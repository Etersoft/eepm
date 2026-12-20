%def_disable sepplay

%define _unpackaged_files_terminate_build 1
Name: eepm
Version: 3.64.77
Release: alt1

Summary: Etersoft EPM package manager

License: AGPL-3.0+
Group: System/Configuration/Packaging
Url: http://wiki.etersoft.ru/EPM

Packager: Vitaly Lipatov <lav@altlinux.ru>

# Source-url: https://github.com/Etersoft/eepm/archive/refs/tags/%version.tar.gz
Source: %name-%version.tar

BuildArchitectures: noarch

%if "%_vendor" == "alt"
Obsoletes: epm
Provides: epm = %EVR

# FIXHERE: Replace with target platform package manager
Requires: apt rpm

Conflicts: rpmbasefix

%endif

%if_disabled sepplay
Conflicts: eepm-play < %EVR
Provides: eepm-play = %EVR
%endif

AutoProv:no
AutoReq:no

# TODO: drop gzip (used in some pack.d/repack.d/play.d)
Requires: coreutils diffutils findutils file gawk grep gzip less sed bash termutils

%description
Etersoft EPM is the package manager for any platform
and any platform version. It provides
universal interface to any package manager.
Can be useful for system administrators working
with various distros.

See detailed description here: http://wiki.etersoft.ru/EPM

%package repack
Summary: Etersoft EPM package manager (repack requirements)
Group: System/Configuration/Packaging
Requires: %name = %EVR
Requires: alien cpio dpkg patchelf
Requires: 7-zip
%if "%_vendor" == "alt"
Requires: eepm-rpm-build
%else
Requires: /usr/bin/rpmbuild
%endif

%description repack
This package has requirements needed for using epm repack on ALT
(repack rpm packages and repack/install deb packages).

See https://bugzilla.altlinux.org/show_bug.cgi?id=34308 for
a discussion about extra requirements.


%package play
Summary: Etersoft EPM package manager (epm play command)
Group: System/Configuration/Packaging
Requires: %name = %EVR

AutoProv:no
AutoReq:no

%description play
This package contains epm play command for install
packages from vendor's sites.

See https://bugzilla.altlinux.org/48465 for
a discussion about epm play security.

%package full
Summary: Etersoft EPM package manager (optional useful tools)
Group: System/Configuration/Packaging
Requires: %name = %EVR
# parallel gzip for 3x faster content index decompression (epm sf)
Requires: pigz
# fuzzy finder for interactive package selection (epm play, wildcard expansion)
Requires: fzf
# fast download utility with parallel connections (epm play, eget)
Requires: aria2

AutoProv:no
AutoReq:no

%description full
This metapackage contains optional but useful dependencies
for better EPM performance and user experience:
- pigz: parallel gzip for faster content index search (3x speedup)
- fzf: fuzzy finder for interactive package selection
- aria2: fast download utility with parallel connections

%prep
%setup

%build
make -C po

%install
%make_install install DESTDIR=%buildroot \
	datadir=%_datadir bindir=%_bindir mandir=%_mandir \
	sysconfdir=%_sysconfdir version=%version-%release
%make_install -C po install DESTDIR=%buildroot \
	datadir=%_datadir
%find_lang %name
cat >%buildroot/%_bindir/rpmbasefix <<EOF
#!/bin/sh -x
exec epm --verbose fix
EOF
%if "%_vendor" == "alt"
    chmod 0755 %buildroot/%_bindir/rpmbasefix
%else
    rm -v %buildroot%_bindir/rpmbasefix
%endif

%files -f %name.lang
%doc README.md TODO LICENSE
%dir %_sysconfdir/eepm/
%dir %_sysconfdir/eepm/conf.d/
%dir %_sysconfdir/eepm/pack.d/
%dir %_sysconfdir/eepm/repack.d/
%dir %_sysconfdir/eepm/prescription.d/
%dir %_sysconfdir/eepm/desktop.d/
%dir %_sysconfdir/eepm/desktop-manager.d/
%config(noreplace) %_sysconfdir/eepm/eepm.conf
%config(noreplace) %_sysconfdir/eepm/serv.conf
%config(noreplace) %_sysconfdir/eepm/*.list
%config(noreplace) %_sysconfdir/eepm/repack.d/*
%config(noreplace) %_sysconfdir/eepm/pack.d/*
%config(noreplace) %_sysconfdir/eepm/prescription.d/*
%config(noreplace) %_sysconfdir/eepm/desktop.d/*
%config(noreplace) %_sysconfdir/eepm/desktop-manager.d/*
%_bindir/epm*
%_bindir/eepm
%_bindir/serv
%_bindir/distr_info
%_bindir/esu
%if "%_vendor" == "alt"
%_bindir/rpmbasefix
%endif
%dir /var/lib/eepm/
%dir /var/cache/eepm/
%_man1dir/*
%_datadir/%name/
%if_enabled sepplay
%exclude %_bindir/epmp
%exclude %_datadir/%name/epm-play
%else
%dir %_sysconfdir/eepm/play.d/
%config(noreplace) %_sysconfdir/eepm/play.d/*
%endif
%_sysconfdir/bash_completion.d/serv
%_sysconfdir/bash_completion.d/eepm
%_datadir/zsh/Completion/Linux/_serv
%_datadir/zsh/Completion/Linux/_eepm
%_datadir/fish/vendor_completions.d/*pm*.fish

%files repack

%if_enabled sepplay
%files play
%_bindir/epmp
%_datadir/%name/epm-play
%dir %_sysconfdir/eepm/play.d/
%config(noreplace) %_sysconfdir/eepm/play.d/*
%endif

%files full
# metapackage, no files

%changelog
* Mon Dec 21 2026 Ivan Mazhukin <vanomj@altlinux.org> 3.64.77-alt1
- epm play veeam-agent: switch to Veeam Agent 13 repo, install kernel headers, fix blksnap dkms build
- epm play vuescan: take the current version from files/, not from oldfiles/
- epm play xppen: fix detection of 4.0.21 (broken data-ext), add pack.d for extensionless deb, set real version
- tests: update_versions.sh: record removed logs in the git history
- epm release-upgrade and release-downgrade: normalize alt branches and suggest targets
- tests: cover alt release branch aliases and target suggestions
- epm repo set: accept deferred with a capital d
- epm downgrade: propagate apt transaction failures
- tests: cover deferred repo set and apt downgrade status
- epm release-downgrade: preserve ximper packages when switching to deferred
- tests: cover the ximper downgrade to deferred
- epm pack 64gram: handle the renamed executable
- epm play blockbench: use the deb package on alt linux
- epm repack brew: exclude elf fixtures from dependency scanning
- epm repack clion: skip musl libc dependencies
- epm repack rider: skip musl libc dependencies
- epm play epic-games-launcher: replace the legacy rpm in one transaction
- epm play flameshot: install packaged release artifacts from zip
- epm repack flclashx: drop the optional jvm dependency
- epm play fluxcast: resolve the stable tag without the github api
- epm repack grdcontrol: install a default service configuration
- epm play jellyfin: use fedora 43 updates and detect the runtime
- epm play joint: use the new upstream package and service name
- epm play kimi-code: select a stable cli release
- epm repack mtslink: break the cross-filesystem icon hardlink
- epm play openide: recover eap downloads from the archive index
- epm play osu-lazer: use the upstream lazer release tag
- epm repack packet-tracer: make example directories cleanable
- epm play r7-office-organizer-pro: use the official pro download page
- epm play reach: use the build number in the rpm url
- epm repack rustdesk: find the app separately from libdrmtap
- epm repack svp4: support the system qt6 dependencies
- epm play teamspeak: handle the current tar.xz release
- epm repack teamviewer: remove shell plugins with a missing qt library
- epm play telegram: treat zero as an unknown checked version
- epm play trae: use the cdn build number for the default download
- epm play unifiedremote: resolve the versioned download url
- epm play wing: download the versioned package directly
- epm repack zoom: remove all unused eglfs plugins
- epm play bazarr: resolve the stable tag without the github api
- epm play amethyst-mod-manager: fix dwarfs appimage extraction
- epm play sunshine: use a compatible build on alt p11
- epm play epic-games-launcher: preserve legacy package removal
- epm play reach: keep all builds eligible for latest
- epm play space-client, webex: provide ffmpeg 7 compatibility on sisyphus
- epm play trueconf-server: install missing boost libraries on sisyphus
- epm play okular-csp: make cryptopro optional for the viewer on alt
- epm pack davinci-resolve: reduce temporary disk usage
- epm play marktext: use official appimages
- epm repack kyodialog: keep bundled pypdf3 for the cups prefilter
- epm repack kyodialog: fix invalid escape in bundled pypdf3
- epm play zoom: use i386 for 32-bit deb downloads
- epm play thinlinc-client: select available builds for armhf and aarch64
- epm play wps-office: use wget to avoid html redirects
- epm play synology-drive: skip the incompatible nautilus overlay on older libstdc++
- tests: collect direct play urls and retry missing ipfs downloads
- make-press-release.sh: format release notes as Telegram articles
- epm repack kyocera: support phase 10 and update sane integration (github #913)
- scanner-driver-avision: improve SANE integration and USB permissions
- epm play: add nagstamon (desktop status monitor for monitoring systems)
- epm play podman-desktop: match x64 archives since 1.25.0 (eterbug #18636)
- epm play: add telemost (unofficial Yandex Telemost client for Linux)
- epm play: add bothub-code-cli and bothub-code-desktop (AI coding agent)
- epm play: add orca-ide (IDE for parallel AI coding agents)
- epm play: add mostik (unofficial Yandex Telemost client)
- epm play jdownloader2: use installer link (eterbug #19064)
- epm play: fix gettext error for unsupported --print-url (eterbug #20290)
- testsuite: keep curl and gettext on autoremove and limit CI runtime (eterbug #19712)
- epm play remotedesktopmanager: repack the DEB on ALT Linux (eterbug #18617)
- epm upgrade, downgrade: track excluded package holds per provider (eterbug #20444)
- epm repo switch: support Deferred BETA on ALT (eterbug #20469)
- epm repo fix: handle tabs and preserve comments in ALT sources.list (eterbug #20776)
- epm repack: handle package sets and recipe overrides (eterbug #20175)
- epm play waywallen: install desktop integrations
- epm play: add localized script descriptions
- epm play: returned orion browser (eterbug #21120)
- epm repo: support deferred-testing and deferred-unstable channels
- epm play: added lumo code (eterbug #21326)
- epm play.d/common.sh: skip redundant rpm release for catalog versions with a numeric build
- epm play: add affinity AppImage package
- epm remove-old-kernels: escape literal plus in awk pattern for gawk 5.4

* Wed Dec 09 2026 Ivan Mazhukin <vanomj@altlinux.org> 3.64.76-alt1
- serv: fix --show-command-only (eterbug #20291)
- epm update-kernel: build apt cache once per run for a regular user (eterbug #20585)
- epm-sh-functions: add set_aptcache: read apt cache via passwordless sudo for a regular user, use it in update-kernel (eterbug #20585)
- epm search, info, policy, whatdepends, list: use set_aptcache for fast apt-cache access by a regular user (eterbug #20585)
- epm play davinci-resolve: add automatic Blackmagic download
- epm update-kernel: query apt ids of the kernel image once (eterbug #20585)
- epm repack opencode-desktop: support ai.opencode binary (since 2.4.5), do not duplicate Categories
- epm: use set_aptcache for the rest of apt-cache calls (show, depends, rdepends, showpkg, list-extras, list-nodeps) (eterbug #20585)
- epm play opencadstudio: added aarch64 builds
- epm play wps-office: update int to 12 (eterbug #20630)
- epm-check_updated_repo: save_installed_packages: append to installed-via-epm instead of overwriting
- epm-check_updated_repo: save_installed_packages: save package names instead of package file paths
- epm play: add sejda-desktop (Sejda PDF Desktop editor)
- epm play: add android-sdk (Android SDK Command-line Tools)
- epm repack.d/common.sh: mark_config_noreplace: replace config from deb conffiles
- epm play: add gitflic-server (GitFlic self-hosted server, free on-premise build)
- epm repack epson-inkjet-printer-201401w: link PPD dir to /usr/share/ppd
- epm prescription switch-to-nvidia: drop packages missing in ALT repo (altbug #61627)
- epm play: add epson-inkjet-printer-201401w (Epson L130/L220/L310/L360/L455 series printer driver)
- epm play: add devilutionx (Diablo and Hellfire engine port, https://github.com/Etersoft/eepm/issues/874)
- epm play gosplugin: add query string to bypass stale CDN cache (gh #877)

* Thu Dec 03 2026 Ivan Mazhukin <vanomj@altlinux.org> 3.64.75-alt1
- epm play: added eclipse (Eclipse IDE, all EPP editions)
- epm repack: pack a tar with yaml from packrules.list pack.d scripts without alien
- epm-sh-functions: add get_elf_class(), detect ELF without the file utility
- epm repack.d: use get_elf_class instead of the file utility
- epm play sunshine: use the Fedora 43 build and epm play libicu77 instead of ICU from koji
- epm repack Sunshine: support 2026.1127 (system Qt 6 tray, used libminiupnpc)
- epm play: added solidcraft (eterbug #20288)
- epm play: added anicraft (eterbug #20288)
- epm play: added artcraft (eterbug #20288)
- epm play: added materialcraft (eterbug #20288)
- epm play: added texturecraft (eterbug #20288)
- epm play: added yamusic-rs (eterbug #20302)
- epm play gigaide: fix renamed upstream archive (eterbug #20340)
- epm play renamemytvseries: fix download page and desktop launcher (eterbug #18588)
- epm play figma-linux-next: use DEB on ALT (eterbug #20361)
- epm repack portmaster2: fix service startup and GUI dependency (eterbug #20341)
- epm play unigine-heaven, unigine-valley, unigine-superposition: fix download URLs (eterbug #20363)
- epm play: add rutoken-plugin (rutoken plugin for digital signature in browsers)
- epm play: add rtcontrolcenter (rutoken control center)
- epm play: add rutoken-logon (os and domain logon with rutoken)
- epm play: add kontur-plugin (kontur.plugin for cryptographic operations in skb kontur services)
- epm play: add rms-viewer (rms remote access viewer)
- epm play: add libicu71 (icu 71.1 runtime libraries for red os 8 apps)
- epm play: add space-client (spacevm vdi thin client)
- epm play: add breez (breez messenger client)
- epm play: add sarma-player (sarma.player video player, demo version)
- epm play: add cryptoarm-gost (file signing and encryption with gost cryptography)
- epm play: add ideco-client (vpn and ztna client for ideco ngfw)
- epm play: add distkontrol-usb-client (use usb devices over a network)
- epm play: add nio-usb-client (nio-eusb usb hub over network client)
- epm repack.d/common-java.sh: add ALT alternatives for JDK packages
- epm play bellsoft-java11-full: switch to latest 11 from GitHub releases, add alternatives
- epm play: add liberica-jdk (liberica jdk full with selectable lts version)
- epm play: add axiomjdk-pro (axiom jdk pro with selectable lts version)
- epm play: add pvs-studio (static code analyzer for c and c++)
- epm play: add r7-graphics (r7 graphics diagram editor)
- epm play: add nanolm (nanosoft license manager server for nanocad)
- epm play: add t-flex-cad (t-flex cad parametric 2d/3d cad system)
- epm-sh-create-rpm: escape '' in the file list generated from tarballs
- epm play: add yuchat (corporate messenger)
- epm play: add dion (video conferencing)
- epm play: add joint (remote access, pro32connect/getscreen)
- epm play: add svodly (personal and small business finance accounting)
- epm play: add r7-fileexpress (r7 file-express, r7-disk desktop client)
- epm play: add topomatic360 (bim/ifc model viewer)
- epm play: add everty-desk (everty desk remote access, rustdesk based)
- epm play: add trustviewer (free remote access)
- epm play: add 10-strike-nmagent (10-strike network monitor agent service)
- epm play: add artipic (raster graphics editor)
- epm play: add cryptoarm-sign (digital signature and file encryption)
- epm play: add vinteo-screencast (content sharing for vinteo videoconferencing)
- epm play: add communigate-desktop (communigate pro desktop client, samoware successor)
- epm play: add blitz-sc-plugin (blitz smart card plugin for browsers)
- epm play: add pdfcommander (pdf viewer and editor)
- epm play: add credo-viewer (tim credo viewer for credo projects)
- epm play: add credo-3dviewer (tim credo 3d point cloud viewer)
- epm play: add panorama-mini (gis panorama mini geographic information system)
- epm play: add robbo-scratch (visual programming environment for robbo educational robotics)
- epm play: add kesl (kaspersky endpoint security for linux, vendor package installed as is)
- epm play: list vendor packages of SKIPREPACK apps as installed on rpm systems
- epm full-upgrade: run epm play --update all with --force too (--force is inherited via EPM_OPTIONS)
- epm upgrade, downgrade: abort when excluded package hold fails (eterbug #20444)
- epm play: fail update all when version check fails (eterbug #20450)
- epm repo pkgupdate: preserve other RPM architectures (eterbug #20447)
- epm repo restore: restore deb822 sources files (eterbug #20448)
- epm play tonkeeper: fix repacking on ALT Linux (eterbug #20457)
- github ci: install zstd in Debian bootstrap (eterbug #18828)
- epm repack: check Python ABI by CPython extension suffix (eterbug #20244)
- epm repack: detect Python dependency package prefix (eterbug #20244)
- epm repack: detect Python stdlib modules with a static fallback (eterbug #20244)
- epm search: handle indented DNF5 results in short output
- epm play portprotonqt: use upstream packages and fix Fedora dependencies
- epm play: guard --print-url in install-only recipes (eterbug #20290)
- epm pack protonup-qt: fix read-only AppImage permissions (eterbug #17377)
- epm play abacusai: switch to standalone CLI package (eterbug #19029)
- epm play: add abacusai-desktop (eterbug #19029)
- epm play: added aws (eterbug #20478)
- epm repo index: propagate architecture indexing failures (eterbug #20449)
- epm-sh-functions: set_sudo: add run0 support (eterbug #20328)
- serv edit: add run0 support
- epm autoremove: allow on AstraLinux 1.8 and newer (eterbug #20410)
- epm install: print commands for ALT task install with --show-command-only (eterbug #20446)
- epm prescription: recognize options at any position (bug 20492)
- epm prescription switch-to-pipewire: replace [[ bashism with POSIX test
- epm prescription wine: recognize --only-i586 after play arguments
- epm play.d/common.sh: look for bin/epm relative to the script dir, not the current dir
- epm play: added mailcraft (eterbug #20483)
- epm play: added notecraft (eterbug #20483)
- epm play: add gigacode-cli (gigacode ai coding assistant cli)
- epm play: add gigacode-desktop (gigacode ai assistant desktop app)
- epm repack cnrdrvcups-ufr2-uk: patch libjbig soname in all cnjbig* binaries
- epm play: add cnrdrvcups-ufr2lt (Canon UFR II LT printer driver)
- epm repack cnrdrvcups-ufr2-uk: require libjbig.so.2.1 instead of installing it during repack
- epm play: added herdr (eterbug #20530)
- epm play: drop lolka

* Wed Nov 25 2026 Ivan Mazhukin <vanomj@altlinux.org> 3.64.74-alt1
- epm release-upgrade: Fedora: upgrade the running system via distro-sync --allowerasing by default, add --offline (system-upgrade download --allowerasing and reboot, not possible in containers and chroot), require dnf-plugin-system-upgrade only for dnf4
- erc: extract Qt Installer Framework installers (.run) via embedded 7z components, do not treat them as makeself
- epm pack amnezia-vpn: extract Qt Installer Framework components via erc instead of running the installer (it runs post_install.sh via sudo on the host)
- epm play: added crush (eterbug #19913)
- epm pack kwi: copy all libUnion* libraries (nightly added libUnionQuickPrivate)
- epm play.d/common.sh: treat vendor packages installed as is with SKIPREPACK as managed by epm play (fix --installed and --update)
- epm play.d/common.sh: allow apps to remove additional packages via get_remove_packages()
- epm play: add postgrespro-1c (PostgreSQL for 1C from Postgres Professional, major versions 14-18, installed from vendor packages as is)
- epm play: add deepseek-harness-desktop (desktop app for DeepSeek Harness)
- epm install: do not disable scripts in packages built by Etersoft Korinf (Vendor "Etersoft Korinf" or Etersoft builder BuildHost)
- epm install, epm remove: warn that --noscripts is not supported for deb packages
- epm play pgadmin4: use rhel-10 build for python 3.12 and as fallback (fedora-40 and fedora-42 repos are removed upstream)
- github ci: declare workflow permissions (eterbug #18828)
- github ci: expose PR test results (eterbug #18828)
- github ci: enable Debian non-free repositories (eterbug #18828)
- epm play epic-games-launcher: use deb package
- epm play: add grok-bot (Grok Bot desktop agent from xAI)
- epm play: suggest similar apps via substring match when fzf is missing
- epm play: add Ceno Browser for Windows via Wine
- epm repack rustdesk: support libxdo4 via xdotool dependency (fixes #866)
- repack.d/common.sh: create_file: quote destination path (paths with spaces)
- epm repack: preserve paths with spaces when scanning library dependencies
- epm play libreoffice: use 3-part version in TDF download URL
- epm play spo-anketa: update to 1.3.7, follow the new site build to find the download URL
- epm play saby: fix startup and replace obsolete sbis-plugin (eterbug #19851)
- epm play: added horizon launcher (eterbug #20136)
- epm play: added agent-browser (eterbug #20066)
- epm play: added agent-desktop (eterbug #20066)
- epm play: added lightpanda (eterbug #20066)
- epm play: added oh-my-pi (eterbug #20213)
- merge pull request #869 from Boria138/omp
- epm play code: do not fall back to 1.106.3 when libwebkit2gtk-4.1 is not installed
- epm play: add FluxCast
- epm repack mattermost-desktop: handle the renamed executable
- epm play: add git-writer (git-backed markdown notes)
- epm play: add ladybird (independent web browser)
- epm play: added kilo-desktop (eterbug #20303)
- epm play: add streamtube (native youtube client)

* Fri Nov 06 2026 Ivan Mazhukin <vanomj@altlinux.org> 3.64.73-alt1
- epm play: add chimbabenchcl (OpenCL benchmark for CPU and GPU)
- epm play hiddify: fix upstream url (eterbug #17865)
- epm play dmde-con, dmde-gui: add beta edition (eterbug #17865)
- epm play k3s: add prerelease edition (eterbug #17865)
- epm play virtualbox: fix kernel module install (eterbug #17865)
- epm play vostok-browser: fix pack layout (eterbug #17865)
- epm play deltachat: use deb package on ALT (eterbug #17865)
- epm play metasploit-framework: fix repack (eterbug #17865)
- epm install: download package URLs via eget on pacman too (pacman -U <URL> requires the vendor key for the downloaded .sig, no IPFS support)
- epm play: add craft-anything (explore how software works and build your own version)
- epm play chatgpt: add Arch Linux package support (eterbug #19790)
- epm-sh-backend: __get_alt_mirror_baseurl: keep http/https scheme of the configured repo for branch repos (apt-https may be not installed)
- epm play mattermost-desktop: fix install of explicit version (RELEASE is unknown, find the package via get_github_url)
- epm play common.sh: is_repacked_package: check --force before status support, allow repacked packages on distros without status support
- epm status: add RHEL family support (AlmaLinux, Rocky, CentOS Stream, RHEL): original by vendor and .elN release, EPEL is original
- distr_info: detect Oracle Linux as OracleLinux (RHEL based), not Fedora (it has ID_LIKE=fedora)
- epm status: support RED OS 8 package fields (Distribution: redos, Packager: RED SOFT, release red80), thirdparty via original check
- epm status: detect alien converted deb packages as repacked (Maintainer support@eepm.ru, Version -epmN.repacked.)
- epm print: do not print rpm "package is not installed" message as a field value (rpm prints it to stdout)
- epm play: added kwi (eterbug #19841)
- eget: fix aria2 backend saving -O path relative to current dir (eepm#854)
- eget: make aria2 backend respect -q
- epm repack: generalize set_alt_alternatives
- epm play: added Lolka X (eterbug #19883)
- epm play: add bss-crypto-plugin (BSS Crypto Plugin for AB Rossiya bank Internet-Client)
- epm play.d/common.sh: treat vendor deb packages installed as is as managed by epm play (fix --installed and --update on deb systems)
- epm play: report skipped apps in --update instead of silent skip
- epm play firefox: fix download (eterbug #17865)
- epm play penpot-desktop: move to GitHub releases (eterbug #17865)

* Thu Oct 29 2026 Ivan Mazhukin <vanomj@altlinux.org> 3.64.72-alt1
- release_commit: check SRPM before publishing tags
- fix: avoid restarting full-upgrade after a no-op EPM update
- repack: remove upstream repositories and signing keys
- docs: keep agent instructions on the claude branch
- erc: check backend availability only when needed
- erc: extract deb payloads via 7-zip with dpkg-deb and ar fallbacks
- epm repack smart-product-drivers: relocate binaries and libraries to paths without spaces
- epm install: route pacman package urls to file installation
- tests: cover remote package installation routing for pacman
- epm play: added xodus-nexus (eterbug #19729)
- epm play: added lumine-capture (eterbug #19728)
- epm update-kernel: check initrd for the new kernel with sudo if /boot is inaccessible for a user
- epm update-kernel: run installkernel again if initrd for the new kernel is not created
- epm play: add koharu (ml-powered manga translator)
- epm repack: convert all hyphens in version to plus before digit and to tilde otherwise, apply to EPM_REPACK_VERSION too
- epm pack.d/generic-appimage.sh: take numeric build suffix into version, do not treat -amd64 as -a pre-release suffix
- epm pack.d/generic-appimage.sh: report X-AppImage-Version not starting with a digit
- eepm.spec: drop dead _vendor == arch check for 7zip require (Korinf maps 7-zip via pkgrepl)
- epm prescription i586-fix: drop primus (removed from Sisyphus, closes Etersoft/eepm#702)
- epm prescription i586-fix: add pipewire-libs (no sound in 32 bit games, closes Etersoft/eepm#701)
- epm install: keep i586-only packages from ALT tasks, drop only i586- duplicates of 64 bit ones (closes Etersoft/eepm#604)
- epm repo addkey: fix armored key dearmor on deb systems, put key to /etc/apt/trusted.gpg.d/<name>.gpg instead of deprecated apt-key
- epm play: add kompas3d-study (KOMPAS-3D Study educational version)
- epm-sh-backend: use deb822 system sources (*.sources) in temporary APT config for repo/package installs
- epm repack.d: add rules for KOMPAS-3D Study packages (skip requires to libs bundled in other Ascon packages, add kompas-study-v25 command)
- epm play kodik: fix package url and add aarch64 support (eterbug #17865) (#836)
- epm play muse-code: fix versioned download (eterbug #17865) (#837)
- epm play terax: fix package url and desktop entry (eterbug #17865) (#838)
- epm play lemonade-server: fix installation (eterbug #17865) (#829)
- epm play discord: assemble complete app from distro packages, disable updater (no runtime downloads)
- epm play v2rayn: fix update and aarch64 support (eterbug #17865) (#840)
- epm play dorion: select package by CEF availability (eterbug #17865) (#841)
- epm play xnview, xnconvert: fix repack (eterbug #17865)
- epm-sh-altlinux-contents-index: download contents_index.gz from the Etersoft mirror via https if rsync fails (do not fall back to the uncompressed 280M index)

* Wed Oct 21 2026 Ivan Mazhukin <vanomj@altlinux.org> 3.64.71-alt1
- epm play whatsie: add missing Qt WebChannel dependency (eterbug #17865)
- epm play openshot: fix repack (eterbug #17865)
- epm install: fail if task repo is not available instead of installing packages from system repos
- epm print binpkgfilelist: return real file names and compare sourcerpm exactly (eterbug #19698)
- epm repo set: install curl before removing repos for dnf on ALT (needed to download mirror key)
- epm update: check latest EPM version in Korinf directly, app-versions as fallback
- epm release-upgrade: suggest 'epm release-upgrade TO' after failed upgrade, explain rpm disk space overestimation on big block fs (ZFS)
- epm update-kernel: fail if initrd for the new kernel is not created (ALT bug 61092)
- epm update-kernel: install explicitly requested kernel (-t/-r) even if no kernels are installed
- epm update-kernel: compare kernel versions without flavour when searching the next flavour (ALT bug 51945)
- epm remove-old-kernels: do not take the booted kernel as backup, keep the previous kernel if backup is not determined (ALT bug 53849)
- epm remove-old-kernels: remove only the kernels listed in the command line (ALT bug 55852)
- epm update-kernel: install modules installed for the booted kernel, not for older kernels of the flavour (ALT bug 29408)
- epm remove-old-kernels: accept listed kernels with arch suffix (rpm -q output)
- epm upgrade: use common task install code with epm install (task repos for dnf, TASK/pkg syntax)
- epm install: support name=version for yum and dnf (exp_with_rpm_version, shared with update-kernel)
- epm-sh-functions: add sudocmd_dnf (--assumeno in dry run mode, ignore its error), use it in install/upgrade/remove/autoremove/dedup
- epm-sh-altlinux: add __alt_has_installed_kernels, use it in update-kernel and remove-old-kernels
- epm install: drop get_current_kernel_flavour, use __ak_flavour_from_release for kernel module flavour
- epm update-kernel: add --set-default to make an installed kernel default for boot (ALT bug 38888)
- makefile: keep symlinks (play.d aliases) on install instead of copying targets
- epm play: add epic-games-launcher (Epic Games Launcher, official AppImage)
- tests: install curl and gettext explicitly in test_all.sh
- epm-query: add resolve_installed_packages (names, virtual names, files; several providers after confirmation like dnf)
- epm installed: add --resolve to print installed package names for package names, virtual names or files
- epm mark: use resolve_installed_packages, ask before marking all providers of a virtual name (marked all silently before)
- epm qf: retry usrmerged path for explicit file (dpkg knows only /usr/bin/bash), return dpkg -S error, skip diversions and split several owners
- epm-query: resolve file paths to their owner packages via epm qf code (works on deb, uses link target for unowned symlinks)
- epm: do not resolve file arguments with realpath (changed the owner of /bin/sh in queries, partially reverts 7b7b2f444)
- epm install/upgrade: do not drop plain package names given together with task packages (installed from the repos)
- distr_info: detect Void Linux by os-release (NAME=Void, vendor void)
- epm repo enable/disable: do not require root when EPM_APT_SOURCES_ROOT or EPM_APT_SOURCES_LIST is set
- epm full-upgrade: do not hide output of eepm package update
- epm update: show commands and set timeouts for network requests when checking for the latest epm version
- epm play orca-slicer: switch to OrcaSlicer/OrcaSlicer repo and new AppImage names (was stuck on old release), add aarch64
- epm play: add qidistudio (QIDI Studio, slicer for QIDI 3D printers)
- epm play photosuite: remove unavailable application (eterbug #17865)
- epm play zcode-desktop: fix package name (eterbug #17865)
- epm play waywallen: fix repack (eterbug #17865)
- epm play: add Millennium
- epm play orca-slicer: support old AppImage names for versions up to 2.2.0 (app-versions still has 2.2.0)
- epm play: add vtcode (VT Code, Rust terminal coding agent)
- epm play: add activinspire (Promethean ActivInspire for interactive whiteboards)
- epm play activinspire: install Russian help and shared resources
- repack: scan lib requires of files with spaces in path (/opt/SMART Technologies)
- epm play: add smart-product-drivers (SMART Board drivers, eterbug #19724)

* Thu Oct 15 2026 Ivan Mazhukin <vanomj@altlinux.org> 3.64.70-alt1
- epm repo mirrors/change: support dnf on ALT in all repo modes
- epm: support APT-RPM repos (type=apt-rpm) for dnf on ALT
- epm query: check dpkg package state for installed check (eterbug #19294)
- epm play mssql-tools: fix reinstall after removal (eterbug #19294)
- epm play: added procdump (Sysinternals process dump utility)
- epm play: added filmcraft (eterbug #19678)
- epm play: added vectorcraft (eterbug #19678)
- epm play: added lightcraft (eterbug #19678)
- epm play: added designcraft (eterbug #19678)
- epm play: added effectcraft (eterbug #19678)
- epm play: added photocraft (eterbug #19678)
- epm play: added pdfcraft (eterbug #19678)
- epm play: added gridcraft (eterbug #19678)
- epm play: added cadcraft (eterbug #19678)
- epm play: added deckcraft (eterbug #19678)
- epm play: added soundcraft (eterbug #19678)
- epm play: added wordcraft (eterbug #19678)
- epm play: added figcraft (eterbug #19678)
- epm play: added artcraft-launcher (eterbug #19678)
- epm play stacer: fix requires (eterbug #17865)
- epm play bitdesk: fix repack (eterbug #17865)
- github ci: test app editions and dependent plays (eterbug #18828)
- epm play common.sh: install zstd for rpm repository metadata (eterbug #17865)
- epm list: honor --short for installed packages
- epm play: added session-desktop (Session private messenger)
- epm repack: add shared runtime dependencies for Rust winit applications
- epm repack designcraft: add runtime dependencies
- epm repack effectcraft: add runtime dependencies
- epm repack lightcraft: add runtime dependencies
- epm repack vectorcraft: add runtime dependencies
- epm repack filmcraft: add runtime dependencies
- epm repack photocraft: add runtime dependencies
- epm play pdfcraft: add runtime dependencies and printcraft alias
- epm repack wordcraft: add runtime dependencies
- epm repack gridcraft: add runtime dependencies
- epm repack deckcraft: add runtime dependencies
- epm repack cadcraft: add runtime dependencies
- epm repack soundcraft: add runtime dependencies
- epm play: add Open CAD Studio
- epm play: add Penguin Mail
- epm play: add MultiTool
- github ci: use Etersoft mirror for ALT jobs (eterbug #18828)
- epm pack hytale-launcher: support update container format (eterbug #17865)
- release_commit.sh: automate release workflow (eterbug #17829)
- epm play: add cisco secure client (anyconnect vpn)
- epm repo mirrors: show mirror date (Last-Modified of pkglist) in speedtest
- release_commit.sh: fix gita preflight (eterbug #17829)

* Sat Oct 10 2026 Vitaly Lipatov <lav@altlinux.ru> 3.64.69-alt1
- epm play codex: move glibc voice host to separate codex-voice variant (eterbug #19633)
- epm play: add amnezia-vpn (AmneziaVPN client for self-hosted VPN)
- etc/packrules.list: add amnezia-vpn rule for AmneziaVPN .run installer
- epm reinstall: pass -y to dnf/yum with --auto and keep backend exit code (eterbug #19572)
- epm addrepo: write /etc/yum.repos.d/alt-<branch>.repo for dnf on ALT (eterbug #19644)
- epm removerepo: support 'all' for dnf/yum backends
- epm repo save/restore: support /etc/yum.repos.d for dnf/yum backends
- epm repo set/change: do not use apt mirrors for dnf on ALT
- epm addrepo: check ALT dnf repo via dnf makecache and import ALT keys to rpmdb
- epm addrepo: support deferred repos for dnf on ALT
- epm: apply EPM_BACKEND from eepm.conf and export it for nested calls
- epm-sh-backend: recognize backend names with digits (dnf5:pkg) and set DNFCMD for them
- epm-sh-backend: allow full backend names with dash (apt-rpm:pkg)
- epm-sh-altlinux: add __alt_dnf_baseurl/__alt_dnf_archlist and use them in addrepo
- epm-sh-backend: support branch/named repo syntax for dnf on ALT (--repofrompath/--enablerepo)
- epm-sh-backend: return exit code from repo/backend argument processing
- epm-sh-backend: allow dash and dot in repo name for repo/package syntax (deferred-beta/pkg)
- epm assure: hint to add repos when dnf on ALT has no repos
- epm addrepo: handle all repo kinds for dnf on ALT (any case branch, .repo, dir, URL, help, --dry-run)
- epm removerepo: remove dnf repos by file name or repo id, skip apt-only ALT repo kinds
- epm repolist: support --all/--disabled/patterns for dnf, use repoinfo for --verbose
- epm-sh-backend: do not refuse copr/owner/project/pkg for dnf on ALT
- epm repo enable/disable: set enabled= in /etc/yum.repos.d for dnf (by name or repo id, fix swapped dnf4 options)
- epm repo status: support dnf (check metadata age)
- epm repo switch/fix/clean: support dnf on ALT (rewrite alt-*.repo, nothing to fix/clean)
- epm repo addkey/importgpg: import keys to rpm db and /etc/pki/rpm-gpg for dnf on ALT
- epm repo mirrors: refuse for dnf on ALT
- epm repo index: fix option parsing for dnf, default to current dir, use createrepo_c
- epm repo pkgadd/pkgupdate/pkgdel: support flat rpm-md repo for dnf (fixes --put-to-repo)
- epm update: force metadata refresh for dnf (makecache --refresh)
- epm whatdepends: use apt-cache on ALT only with apt, support --short for dnf
- epm conflicts: support dnf
- epm requires: filter base ALT requires and support --short for dnf on ALT
- epm print srcpkgname: add newline to dnf repoquery format
- epm download: remove unreachable dnf branch
- epm history: handle --help/--list for dnf, refuse apt-only options
- epm changelog: install dnf changelog plugin if missed
- epm install: install package files on ALT with dnf via requires and rpm (dnf can't resolve rpmlib() for files)
- epm install: use local repo for package files on ALT with apt only
- epm install/upgrade: install ALT task packages as files for dnf (task repos have no rpm-md)
- epm update-kernel: install kernel and modules via dnf on ALT, keep modules for all kernels (installonly)
- epm install: install kernel modules via dnf on ALT without update-kernel
- epm remove-old-kernels: use dnf remove --oldinstallonly on ALT with dnf
- epm autoremove: use dnf autoremove on ALT with dnf
- epm autoremove: support --auto and --dry-run for dnf
- epm autoorphans: use dnf repoquery --extras on ALT with dnf
- epm dedup: use dnf remove --duplicates for dnf
- epm mark: use apt hold/apt-mark on ALT only with apt
- epm mark: use builtin dnf5 versionlock and parse its list format
- epm upgrade: support --dry-run for dnf, drop duplicated args, keep kernel modules on ALT
- epm downgrade: use dnf downgrade/distro-sync on ALT with dnf, support --auto for dnf
- epm release-upgrade/downgrade: refuse on ALT with dnf
- epm remove: support --dry-run for dnf
- epm remove: fix apt-dpkg name in --dry-run handling
- epm check: do not pass --verbose to dnf5
- epm clean: do not clean dnf cache with --dry-run
- epm update-kernel/remove-old-kernels: fix check for installed kernels on ALT
- epm update-kernel: do not fail on --dry-run with dnf
- epm upgrade/autoremove: do not fail on --dry-run with dnf
- epm contents_index: check gz files with gzip -t, do not remove valid index when erc has no backend
- epm update-kernel: port update-kernel logic for dnf on ALT (modules from booted flavour, headers, latest flavour, -A/-D/-H/--fw/--debuginfo/-d/--no-kernel/-l)
- epm remove-old-kernels: port remove-old-kernels logic for dnf on ALT (keep booted, backup and latest kernels)
- epm update-kernel: escape $ in sed patterns (checkbashisms)
- epm-sh-altlinux-kernel: add update-kernel/remove-old-kernels logic for ALT with apt and dnf backends
- epm update-kernel: use own implementation instead of update-kernel tool on ALT (apt and dnf)
- epm remove-old-kernels: use own implementation instead of remove-old-kernels tool on ALT (apt and dnf)
- epm install: install kernel images and modules via common update-kernel logic on ALT
- epm-sh-altlinux-kernel: compare kernel versions like rpmevrdtcmp (rpmevrcmp, then buildtime)
- epm sf/filelist: retry contents_index retrieving on ALT if the previous one failed
- epm mark: pass -y to dnf mark with --auto
- epm mark: add weak and showweak commands (weak dependency, auto for apt)
- epm mark showauto/showmanual: list package names by install reason for dnf
- epm play: add goodbear-browser (Firefox based browser with Russian Ministry of Digital Development certificates support)
- epm play xnview: install Qt5-based 1.11.7 on CPUs without x86-64-v2 (sse4.2, popcnt)
- epm play xnview: support installing a specific version from old_versions archive
- epm-sh-backend: __use_tmp_apt_with_named_repo: skip duplicate sources (apt-get update hangs on them)
- epm addrepo: add task repos with [vendor] of the task branch (girar signs task repos)
- epm repo addkey: put vendor keys to /etc/pki/apt-gpg/sources (apt-gpgkeys-pki), not to alt-gpgkeys keyring
- epm repo: use apt sources.list for dnf5 with libdnf5-plugin-apt on ALT
- epm addrepo: check repomd.xml signature of Etersoft mirror rpm-md for dnf on ALT
- epm download: support ALT tasks for dnf backends (download rpm files directly, task repos have no rpm-md)
- epm install: install package files via dnf on ALT too (dnf5 can install local rpm now)
- epm: --parallel: select eget backend only for apt-rpm (dnf downloads in parallel itself)
- epm play open-pdf-studio: get URL via get_github_url (file version 2026.39.0 differs from tag v2026.39)
- epm repack open-pdf-studio: replace libtesseract.so.4 with libtesseract.so.5 if there is no tesseract 4 (only C API is used)
- epm play libicu78: install the distro package if available (ALT Sisyphus has libicu78)
- epm play thinlinc-client: use direct URL with build number (there is no directory listing on the site anymore)
- epm play codex: add system config /etc/codex/config.toml (disable app-server daemon auto start and update check)
- epm release-upgrade: allow removing packages when installing release packages (apt-conf-branch- failed with --auto)
- epm-sh-functions: is_url: do not treat repo line "rpm file:/path ..." as ssh URL
- epm-sh-functions: confirm_info: fail with a hint to use --auto if there is no terminal (check /dev/tty can be opened)
- epm repack spravki-bk: remove bundled libgdiplus (alt11 one requires libtiff.so.6 missed on c10f2), use the system one
- epm repack wazuh-agent: move to /opt/wazuh-agent (logs to /var/log, state to /var/lib), create wazuh user via sysusers.d, set group and vendor modes via tmpfiles.d (eterbug #19660)
- erc: add DwarFS AppImage extraction support (eterbug #19242)
- epm play: drop orion browser
- epm play: added photosuite (eterbug #19655)
- epm play: added BedrockOnLinux (eterbug #19651)
- epm play: added blanc web browser (eterbug #19650)
- epm play zed-i18n: fix version
- epm pack codex: use rm -rf for bundled resources (voice libs are read-only, rm asks on a terminal)
- epm play assistant: use YaOrder field to resolve package id from catalog
- epm repack libreoffice-tdf: ignore bundled Qt library requires
- epm-sh-backend: use persistent apt cache dir and fix mirror baseurl detection
- epm play common: support zstd rpm repo metadata
- epm play: added trivalent (eterbug #19641)
- epm play: added trivalent-qt6-ui (eterbug #19641)
- epm play cli-proxy-api: replace cli-proxy-api-plus due upstream repo deletion (eterbug #17865)
- epm play kompas3d: add v25

* Wed Sep 30 2026 Vitaly Lipatov <lav@altlinux.ru> 3.64.68-alt1
- epm play: add gswitch support
- epm play: add open-pdf-studio
- epm play: add komet
- fish completions epm: preserve Fish package descriptions as metadata
- epm play portmaster2: ensure patool dependency before unpacking deb
- epm repack waywallen: add forced Qt6 QML requires
- epm play unityhub: fix install (eterbug #17865)
- epm play happ: add service setup instructions after installation
- epm play: add codexbar-cli
- epm play vintasoft-web-twain-service: fix download url (eterbug #17865)
- epm play betaflight: rename betaflight-configurator to betaflight
- epm play mts-link: migrate to new debian package distribution
- epm play: add quickadb
- epm play: add QtScrcpy
- epm play: add Sharp UD PCL6 package scripts
- epm play telegram: update upstream url (eterbug #17865)
- epm play: unify adbmanager asset URL resolution
- epm play mailspring: fix package architecture (eterbug #17865)
- epm play: add Figma Linux Next
- epm play pantum-r: fix install (eterbug #17865)
- epm pack davinci-resolve: fix packaging (eterbug #18117)
- epm play codex: update repack to musl (eterbug #19633)
- epm repack: support chrome_sandbox in fix_chrome_sandbox
- epm play: added cromite (eterbug #19567)
- epm repack: fix Chromium crashpad permissions
- epm play: added helium (eterbug #19565)
- epm play: add zed-i18n
- epm play trueconf: add Qt5 requires
- epm play: add yandex-document
- epm play spravki-bk: update
- epm play: add Bettbox
- epm play: add amethyst-mod-manager
- epm repack: add check_binary
- epm play rustdesk: fix /opt installation check (eterbug #19568)
- epm play wps-office-cn: add qt5 req (eterbug #19551)
- epm play onlyoffice: add Qt5 QML and Quick requirements
- epm install: remove dpkg options from apt-rpm command
- epm simulate: share APT options with install
- epm play: add libxml2_16 from GNOME 49 runtime
- epm play orion: fix native installation and startup on p11
- epm play: track driver-bound app versions in updates
- epm play: match HPLIP plugin to installed driver
- epm play: add Koda Desktop
- epm play: add Entropy keyboard configurator
- epm contents-index: use rsync for Deferred repos
- epm repo pkgupdate: keep newest package version
- epm play: --installed without app lists installed apps
- eget: fixes for aria2c and wget2
- epm update: check PMTYPE for ALT-specific apt-get update path

* Tue Sep 08 2026 Ivan Mazhukin <vanomj@altlinux.org> 3.64.67-alt1
- commit packed 3.64.66
- epm play freeoffice: fix scraping URL, remove hardcoded YEAR
- epm play freeoffice: restore YEAR variable
- play.d/common.sh: fix PKGNAME lowercasing breaking pack.d lookup on deb systems
- epm status: change --validate to --valid
- epm play: use disabled repos with repo/package install syntax
- serv edit: use --full for /etc/systemd/system units, preserve EDITOR over sudo, restart if running
- epm repack.d/generic.sh: strip leading BOM before inserting python3 shebang
- epm repack pgadmin4-server: require 64-bit libpq/libkrb5 via add_unirequires
- epm repack pgadmin4-server: disable system-site-packages in bundled venv
- epm play sunshine: match any fc* build (fc41 no longer built)
- epm play: add libicu78 (ICU 78.3 runtime libs for Fedora 45 apps)
- epm play sunshine: install libicu78 for libicuuc.so.78 dependency
- epm play: add aeroadmin (remote desktop over Wine)
- epm play: add veeam-agent (Veeam Agent for Linux with ALT repack)
- epm play: add brave-origin (streamlined Brave browser, free on Linux)
- epm play: added NVIDIA GeForce NOW from oficial flatpak repo (eterbug #19180)
- epm play: add libicu77 (ICU 77.1 runtime libraries from Fedora 43)
- epm play: add orion (Orion Browser by Kagi from Flatpak bundle)
- epm play geforce-now: move flatpak extraction to pack.d, hide ostree from shell AutoReq
- epm play: add brother-dcp-t420w (DCP-T420W printer driver, 64-bit)
- epm repack claude-code: create ~/.local/bin/claude symlink if absent
- epm play: add brother-dcp-t510w (DCP-T510W printer driver)
- epm play: add brother-dcp-t720dw (DCP-T720DW printer driver)
- epm desktop: add display manager management and auto-install preferred_dm
- epm repack.d/claude-code.sh: include only readable env.conf files
- epm repack.d/common.sh: skip *.musl.node files in dependency scan
- epm repack: forbid bare libc.so require and fix reqstoplist matching
- epm play assistant: resolve build id dynamically from vendor catalog
- epm play: add lemonade-server (AMD local AI server)
- epm play: add cc-switch (Claude Code/Codex/Gemini CLI assistant)
- epm pack.d: add generic-flatpak for self-contained flatpak bundles
- epm-sh-create-rpm: support conflicts and obsoletes in yaml
- epm pack.d pi: conflict with pi-coding-agent
- epm play pi: switch to earendil-works/pi repo
- epm play: add zcode-desktop (z.ai GLM-5.2 desktop harness)
- epm repack.d: hide duplicate yandex browser desktop launcher
- epm play: add coddy (Coddy Agent - coding agent harness)
- epm-sh-functions: fix get_package_type to use basename for extension detection
- epm repack ayugram-desktop: add forced requires for dynamically linked libraries
- epm play ayugram: use exact RELEASE in download URL pattern
- epm play codex: switch to codex-package tarball, install to /opt/codex
- epm pack.d coddy: fix license to MIT
- epm play.d/common.sh: reinstall if any package from multi-name PKGNAME is missing (eterbug #19203)
- epm-check_updated_repo: skip pkglist entries that cannot be stat'ed
- epm-sh-backend: __generate_alt_sourceslist: reuse configured mirror only if it is a known ALT mirror
- epm reinstall: support repo/package and backend:package syntax
- epm restore: add cpanfile support via Module::CPANfile
- epm restore: extract __epm_restore_emit, drop dead perl_shyaml code
- epm restore: respect explicit file/URL args, fix --dry-run exit code
- epm play.d/common.sh: check_for_product_update: honor get_target_version hook
- epm play virtualbox-extpack: skip redundant reinstall when extpack matches virtualbox
- epm hedgehog: add a hedgehog easter egg by analogy with epm moo
- epm play claude-desktop: switch to official Anthropic apt repository
- epm repack claude-desktop: fix /usr/bin launcher symlink after move_to_opt
- epm upgrade: add --download-only support
- epm downgrade: add --download-only support
- epm play: drop closed app (telega)
- epm play: add pinokio (eterbug #19233)
- epm play torrserver: use gstreamer builds (eterbug #19241)
- epm play: add bruno (eterbug #19232)
- epm play: added grok (eterbug #19210)
- epm play: added Lolka (eterbug #19228)
- epm play: add appflowy (eterbug #19229)
- epm play: add osu-lazer (eterbug #19231)
- epm play: added b4 (eterbug #19208)
- serv: avoid sudo for read-only systemctl commands (eterbug #19199)
- serv completion: handle user services (eterbug #19199)
- ci: fix debian build wrong exit status detection (#eterbug 18828)
- epm play: added muse-code (eterbug #19295)
- epm play ocenaudio: fix Qt6 requires (eterbug #17865)
- epm play: added FlClash (eterbug #19292)
- epm play blender: fix repack for 5.2 (eterbug #17865)
- epm install: preserve temporary APT config during simulation
- epm removerepo: parse regexp option globally
- epm repo disable: propagate regexp option
- epm play: add Legcord
- distr_info: detect Ximper as Sisyphus
- distr_info: prefer ALT_BRANCH_ID for ALT branch detection
- epm repo switch: fix mirror and URL handling for Deferred
- epm release-upgrade: preserve Deferred repositories across package updates
- epm release-upgrade: skip source preparation when repositories already match target
- epm release-upgrade: avoid apt-conf-branch for rolling targets
- distr_info: detect ARM CPU frequencies per CPUFreq domain (eterbug #19452)
- epm install: preserve explicit task devel packages
- fix: suppress suggestions for broken dependencies
- epm prescription: fix switching to nouveau
- epm play: add yaak (eterbug #19413)
- epm play: add crosspaste (eterbug #19412)
- epm play shikiwatch: fix AppImage repack
- epm play kodik: use clean download endpoint (eterbug #17865)
- epm play rstudio: fix repack requires
- epm repack fluffychat: fix requires (eterbug #17865) epm pack fluffychat: fix icon
- epm play librewolf: use Codeberg releases (eterbug #17865)
- epm play: add cherry-studio (eterbug #19247)
- epm play: add kopia (eterbug #19249)
- epm play: add beekeeper-studio (eterbug #19250)
- epm play ayugram: move to flatpak (eterbug #17865)
- epm play rats-search: fix upstream url (eterbug #17865)
- ci: ignore shlibdeps errors in successful debian repacks (#eterbug 18828)
- epm play flclashx: fix repack package name (eterbug #17865)
- epm play git-butler: use upstream download urls (eterbug #17865)
- epm play nomachine: fix upstream package install (eterbug #17865)
- epm play onescript-engine: fix latest package lookup (eterbug #17865)
- epm play openide: fix stable repack and eap download url (eterbug #17865)
- epm play weasis: fix install (eterbug #17865)
- epm play kulibin: fix upstream url (eterbug #17865)
- epm play: add yandex-smart-home-control (eterbug #19325)
- epm play cnrdrvcups-ufr2: fix Canon archive install (eterbug #17865)
- epm repack tsukimi: fix icon url (eterbug #17865)
- epm play lycheeslicer: fix latest install (eterbug #17865)
- epm play jetbrains: fix official download urls (eterbug #17865)
- epm play remotedesktopmanager: fix latest version detection (eterbug #17865)
- epm play pi: fix packed binary permissions (eterbug #17865)
- epm play localsend: fix install on p11 (eterbug #17865)
- epm play portmaster: fix launcher wrapper (eterbug #17865)
- epm play realvnc-viewer: fix upstream url (eterbug #17865)
- epm play deltachat: move downloads to GitHub (eterbug #17865)
- epm play cursor-agent: fix latest version detection (eterbug #17865)
- epm play devin-desktop: use update API for download URL (eterbug #17865)
- epm play aimp: fix install on deb systems (eterbug #17865)
- epm play mssql-tools: add Fedora, ROSA and RedOS support (eterbug #17865)
- epm play xod-ide: fix download url (eterbug #17865)
- ci: test app editions in separate jobs
- epm play samsung-printer: fix installation (eterbug #17865)
- epm play: added plezy (eterbug #19245)
- epm play: added reach (eterbug #19244)
- epm play codex-app: replace it with oficial chatgpt (eterbug #19322)
- epm play sunshine: bundle fedora libs (eterbug #19183)

* Wed Jul 01 2026 Vitaly Lipatov <lav@altlinux.ru> 3.64.66-alt1
- epm repack.d: warn about UPX-packed binaries that hide their library deps
- epm play: add voicekey (voice typing by hotkey)
- epm play: add apple-emoji-linux (Apple Color Emoji font)
- epm play: add brscan4 (Brother SANE scanner driver)
- epm play: add brother-dcp-t310 (Brother DCP-T310 printer driver)
- epm prescription: add flatpak-fix-openh264 (OpenH264 codec for Flatpak)
- epm play.d/common.sh: add get_deb_repo_latest_filename helper
- epm play max: install EL9 rpm with build number kept in version (eterbug #18860)
- epm repolist: support backend syntax (epm repolist stplr:)
- epm prescription: add stplr (install Stapler and add aides repo if none)
- epm play: add aseprite (build locally via stplr from the aides recipe)
- epm prescription stplr: run unprivileged, elevate stplr commands with sudo when not root
- epm play opencode-desktop: drop leftover open-code PKGNAME lines
- epm repack opencode-desktop: fix bin_exec (eterbug #17865)
- epm play r7-office-organizer: fix download (eterbug #17865)
- release_commit.sh: disable publication to the Additives repo
- eget: reject downloaded HTML page before adding to IPFS
- epm play.d/common.sh: add get_rpm_repo_latest_file helper, use fetch_url/ercat
- epm play tailscale: use get_rpm_repo_latest_file helper
- epm play: add wazuh-agent (host security monitoring from the official repo)
- epm repack atom: drop deps already added by add_electron_deps
- epm play aksusbd: add 10.32 as latest default, keep 10.21/10.14
- epm play: add Sigil (multi-platform EPUB ebook editor)
- epm play zerotier-one: use el9 build on openssl3 systems (p11+/Sisyphus)
- epm play google-earth: fix deb package URL (underscores/amd64)
- epm play: add wiimplay (WiiM Play UPnP control point)
- epm-sh-altlinux-contents-index: avoid bashisms (mapfile, process substitution) for bash3/POSIX
- epm play: add Gitea helpers and use them (eterbug #19169)
- epm play portprotonqt: pin fc42 dist and use RELEASE for a glob-free IPFS-able URL
- epm prescription switch-to-pipewire: install and enable wireplumber session manager (no sound without it)
- epm play docker-desktop: update to latest (versionless URL), fix repack for 4.79 layout, drop docker-compose file conflict, require qemu-system-x86
- epm play: add trae (Trae AI IDE)
- fish completion: drop stray URL from repo change/add candidates
- epm play: add libreoffice (official TDF build packed as a single rpm)
- epm play pgadmin4: fix install (match build to system python, repack venv site-packages)
- epm repack ipera-client: add libatomic.so.1 require (bundled libopenal needs it)
- epm play far2l-portable: require glibc >= 2.34, suggest native far2l otherwise
- epm play dbeaver: resolve release asset name via get_github_url (handle old -stable vs new -linux naming)
- epm play yandex-browser: install gstreamer codecs via new prescription (ALT #57450)
- epm play mssql-server: use ubuntu 22.04 build on Astra 1.8 (liblber/libldap 2.5)
- epm release-upgrade: drop vendor signs and retry on any update failure (not only Unknown vendor ID, ALT #51240)
- epm play: add brother-mfc-l2700dn (Brother MFC-L2700DN printer driver)
- epm play: add samsung-printer (Samsung Unified Linux Driver from SULDR)
- epm play yandex-telemost: look in localappdata and disable winemenubuilder
- epm play spo-anketa: read current download URL from the site, update to 1.3.3
- epm play qsp-classic: drop eepm RELEASE from the download URL (fixes 404 on 5.9.5)
- erc: add flatpak bundle support (extract, list, test)
- epm play: add vostok-browser (C01-03 Vostok, Firefox-based, repacked from flatpak via ostree)

* Thu Jun 25 2026 Vitaly Lipatov <lav@altlinux.ru> 3.64.65-alt1
- epm play.d/common.sh: add get_gitlab_url and get_gitlab_tag helpers
- epm play: add lilypond (music engraving program)
- epm play rustdesk: use get_github_url to avoid nightly prerelease
- epm play: add mimo-code (MiMo Code AI coding agent by Xiaomi)
- epm play spo-anketa: update to 1.3.2
- epm play rustdesk: require libxdo.so.3 explicitly
- epm play: add kimi-code (Kimi Code CLI by Moonshot AI)
- epm play: add cups-pdf (virtual PDF printer for CUPS from EPEL)
- epm play anydesk: switch to rpm.anydesk.com repo (anydesk.com blocks wget via Cloudflare)
- epm play: rename windsurf to devin-desktop (eterbug #17865)
- epm play teams-for-linux: add repack due libc issue (eterbug #17865)
- epm play: mention JetBrains in IDE descriptions
- epm play xppen: fix download (eterbug #17865)
- epm play cursor-agent: fix download (eterbug #17865)
- epm play realvnc-viewer: fix download & install (eterbug #17865)
- epm play: add opentabletdrive (eterbug #19165)
- epm play dmde: add package scripts
- epm play: add waywallen
- epm play nextcloud-talk: add package scripts
- epm prescription i586-fix: added freetype
- epm play: replace ElyPrismLauncher with PineconeMC
- epm play t1client: fix install (eterbug #17865)
- epm play hansoft-client: rename for p4-plan-client & fix download(eterbug #17865)
- epm play: added faugus-launcher (eterbug #19097)
- epm play: added PortProtonQt (eterbug #19097)
- epm repack: added python packages support (eterbug #19097)
- epm play: added minigalaxy (eterbug #19097)
- epm play remotedesktopmanager: fix download && fedora install (eterbug #17865)
- epm play tailscale: fix download (eterbug #17865)
- epm play wps-office: rename scripts for consistent sorting
- epm play teamspeak3: fix install (eterbug #17865)

* Sat Jun 06 2026 Vitaly Lipatov <lav@altlinux.ru> 3.64.64-alt1
- epm play opencode-desktop: use distinct package name to prevent confusion (eterbug #17865)
- epm play xppen: scrape vendor page for the latest .deb instead of hardcoded id
- epm play: add operagx (Opera GX gaming browser)
- epm play spo-anketa: switch to native rpm/deb 1.3.1
- epm repack: add opera-gx-stable (mirror of opera-stable)
- epm play: added flclashx (eterbug #19089)
- epm play discord: keep bootstrap (eterbug #19092)
- epm play.d/common.sh: --remove: pass multi-package PKGNAME as separate args
- epm play.d/common.sh: check_for_product_update: pass action context, handle missing app-versions
- epm play saby: install nss-utils, force --repack, ship SabyCenter.service systemd unit
- epm pack Telegram: fix Exec= to telegram-desktop, add StartupWMClass
- erc: check for 7z backend availability before using it for unsupported types
- epm play: add minimax-agent (unofficial native Linux client)
- epm repo mirrors: add Deferred mirror list
- epm pack gosplugin: don't require unzip (eterbug #17865)
- epm play forticlient-vpn: update version (eterbug #17865)
- epm pack fluffychat: get version from URL (etetbug #17865)
- epm pack generic-appimage: strip -x86-64 arch suffix from product name
- epm play: add kulibin (digital educational environment AppImage)
- epm play: add github-store (open-source app store for GitHub releases)
- epm repack github-store: add /usr/bin launcher and install desktop file
- epm repack yandexmusic: add AudioVideo main category so the launcher shows in menu
- epm repack kyocera-sane: replace insecure 40-scanner-permissions.rules
- epm pack generic-appimage: strip _Linux suffix and recognize V-prefixed version
- epm repack ElegooSlicer: provide libbz2.so.1.0 compat for ALT
- epm play: add elegooslicer (OrcaSlicer fork for Elegoo printers)
- epm play orca-slicer: switch to install_pkgurl, drop redundant pack.d script
- epm play: added floorp (eterbug #19131)
- erc: fall back to 7z for tar.* when native (de)compressor is missing
- epm play codex-app: fix work on Wayland
- epm play: drop EOL gemini-cli (eterbug #19128)
- epm play: added antigravity-cli (eterbug #19128)
- epm play guardant: fix PGKURL (eterbug #17865)
- epm repack tsukimi: update icon URL (eterbug #17865)
- epm play manuskript: fix install (eterbug #17865)
- epm play pantum: update universal driver archive
- epm repack clion: fix requires (eterbug #17865)
- epm repack cloudflare-warp: fix install (eterbug #17865)
- epm repack netbeans: fix requires (eterbug #17865)

* Thu May 14 2026 Vitaly Lipatov <lav@altlinux.ru> 3.64.63-alt1
- epm pack torrserver: dereference symlink and quote heredoc to fix install
- epm play: disable obsoleted sbis-plugin
- epm play: add pantum-r (drivers for new Pantum series)
- epm play pantum: drop obsolete AstraLinuxSE/1.7 branch (V1.1.5 from 2019)
- epm play.d/common.sh: detect GitHub API errors instead of silently failing
- epm play warp-terminal: don't use deb to get version on ALT (eterbug #17865)
- epm pack cnijfilter2: fix PKG path (eterbug #17865)
- epm play gemini-cli: fix download & install (eterbug #17865)
- epm play resilio-sync: fix PKGURL (eterbug #17865)
- epm play.d/common.sh: add get_deb_repo_latest_version helper
- epm play unityhub: scrape latest version, fix new URL pattern
- epm play.d/common.sh: add is_version_older helper
- epm play unityhub: pick URL pattern by version for stale app-versions compatibility
- epm play: add ifcplugin (Gosuslugi browser plugin) (eterbug #18752)
- epm play ifcplugin: support deb-based distros too
- epm repack ifcplugin: add Chromium native messaging host symlink
- eget: fall back to original URL for signed CDN redirects with UUID paths
- epm play: add syncthing (continuous file sync from official tarball)
- epm play opencode-desktop: drop aarch64 (upstream has no aarch64 desktop builds)
- epm play --update: use eget --force to overwrite partial download on retry
- epm play: add kimi-cli (Kimi AI coding agent from Moonshot AI)
- epm repack discord: bake real binary into package via updater_bootstrap (no first-launch download)
- epm play saby: install without --scripts, replace postinstall via repack
- epm play sbis-plugin: fix DESRIPTION typo (was not filtered from --list-all)
- distr_info: add OpenWrt to pkgvendor (returns openwrt for ipk pkgtype)
- epm-sh-functions: withtimeout: fall back to running without timeout when missing (e.g. busybox without applet)
- epm simulate: opkg: add missing opkg command prefix
- epm policy: add opkg support via opkg info
- epm repo list: add opkg support (read distfeeds.conf and customfeeds.conf)
- eget: detect busybox wget and skip unsupported --tries option
- epm restore: preserve version constraints when installing
- epm play: added jdownloader2 (eterbug #19064)
- epm play: added equibop (eterbug #19081)
- epm play: added terax (eterbug #19082)
- epm play pureref: don't force curl anymore (eterbug #17865)
- epm play rstudio: fix PKGURL (eterbug #17865)
- epm play codex: fix download (eterbug #17865)
- epm repack edge: ignore libmip without interpreter (eterbug #17865)
- epm play pycharm, idea: use unified pgkname (eterbug #17865)
- epm play v2rayn: use new PKGNAME & fix install (eterbug #17865)
- epm play nomachine: fix download (eterbug #17865)
- epm play pfusp: always repack upstream package (eterbug #17865)
- epm play: added megatools (eterbug #19069)

* Wed Apr 29 2026 Vitaly Lipatov <lav@altlinux.ru> 3.64.62-alt1
- epm pack zen-browser: fix version parsing for multi-segment versions like 1.19.9b
- epm play chromium-gost: use get_github_url to avoid GitHub API call when version is known
- epm play.d: use get_github_url to avoid GitHub API call when version is known
- epm desktop: add niri (scrollable-tiling Wayland compositor)
- epm play/repack portmaster: warn about v1 deprecation and fix data dir creation
- eget: only clear filename for root URL redirects, not all http URLs
- epm play codex/codex-app: check OpenSSL 3 availability before install
- epm repack.d: add Conflicts for teamspeak vs teamspeak5 and kilo vs kilocode
- epm play lenza: fix pkgurl (eterbug #17865)
- epm repack: prefer 7zip package name (eterbug #18828)
- epm play: added pi (eterbug #19040)
- epm play anydesk: fix PKGURL; use browser user agent (eterbug #17865)
- epm play master-pdf-editor: fix package name (eterbug #17865)

* Fri Apr 24 2026 Vitaly Lipatov <lav@altlinux.ru> 3.64.61-alt1
- epm play claude-code: hardcode DOWNLOAD_BASE_URL instead of scraping install.sh
- epm-download: drop wget-log side-effect files before scanning
- epm play common.sh: --force skips app-versions check like --latest
- epm repack karing: fix crashpad permissions and jvm requires
- epm repack.d: add Conflicts between renamed package variants
- epm repack claude-desktop-wine: fix PRODUCTDIR path mismatch with pack.d
- epm repack claude-desktop/claude-desktop-wine: mutual Conflicts

* Mon Apr 20 2026 Vitaly Lipatov <lav@altlinux.ru> 3.64.60-alt1
- epm play: fix PKGNAME to match repacked package names (remove -linux suffix, etc.)
- epm play: fix name differs for fplus-upd-ppd, lexmark-upd-ppd, notepad-next
- epm play: add direct URLs for rocketchat, pstube, powershell to avoid API calls
- epm play eagle: rename pack.d to match new PKGNAME
- epm play mssql-server: switch default from 2019 to 2022 (fix OpenLDAP soname on ALT p11+)
- epm release-upgrade: add dedicated p11 -> Deferred upgrade path
- epm play logseq: fix PKGNAME to match repacked package name
- epm repo change: fix URL pattern matching for all mirror formats
- epm play: sort --list output alphabetically
- epm play radicle: fix cd in pack.d script
- epm play radicle-httpd: fix cd in pack.d script
- epm play sane-panakvs: fix cd in pack.d script
- epm play xerox-spl-driver: fix cd in pack.d script, replace pushd/popd with subshell
- epm play yandex-disk-indicator: fix cd in pack.d script
- epm play cups-drivers-katusham247: fix cd in pack.d script
- epm play cnijfilter2: fix cd in pack.d script
- epm play cnrdrvcups-ufr2: fix cd in pack.d script
- epm play epsonscan2-non-free-plugin: fix cd in pack.d script
- epm play jetbrains-toolbox: fix cd in pack.d script
- epm play levenhuklite: fix cd in pack.d script
- epm play obs-linuxbrowser: fix cd in pack.d script
- epm play jetbrains-toolbox: fix tar name and yaml in pack.d script
- epm play sane-katusham247: fix cd globs and bashisms in pack.d script
- epm play aimp: add repack.d with Conflicts between wine and native versions
- epm repack epson-printer-utility: add add_libs_requires for system Qt5
- epm repack whatsie: switch from hardcoded Qt5 to add_libs_requires (snap moved to Qt6)
- epm repack bellsoft-java11-full: ignore unavailable ffmpeg library versions
- epm repack plex-desktop: ignore bundled libedit, libwrap and libapparmor
- epm play sunshine: fix double fc41 in rpm URL pattern
- epm play telegram=beta: fix double .beta suffix in URL when version from app-versions already ends with .beta
- epm play firefox-nightly: always scrape latest URL instead of using stale app-versions version
- epm play android-studio: fix URL for new codename-based filename (panda3 style)
- epm play android-studio: fall back to latest version when requested version is no longer available
- epm play telegram=beta: fix release tag URL - beta releases use v1.2.3 tag not v1.2.3.beta
- epm play: add openshot (video editor)
- epm play gosplugin: update to 1.3.42, switch to zip installer
- epm desktop hyprland: add hyprland-guiutils to dependencies
- epm repack claude-code: load user env.conf from ~/.claude/
- epm play kyodialog-phase5: fix download URL (download-center -> dam/download-center-cf)
- epm play kyodialog-phase5: fix download URL, pack.d and rename package in repack
- epm play: add kyocera-fs-gdi (FS-1020/1025/1040/1060/1120/1125 GDI driver)
- epm repack kyodialog: remove unnecessary symlink to /usr/share/cups/model
- epm pack.d/common.sh: use realpath -s in return_tar to not resolve symlinks
- epm play warp-terminal: restore original AppImage script (realpath -s fix makes it work)
- epm play: add via (QMK/VIA keyboard configurator)
- epm play gosplugin: use native RPM for ALT/RedOS instead of deb repack
- epm remove: drop unnecessary --force-yes from apt-get remove
- epm download: drop unnecessary --force-yes from apt-get --print-uris
- epm install: replace deprecated --force-yes with --allow-* for apt-dpkg
- epm upgrade/downgrade: replace deprecated --force-yes with --allow-* for apt-dpkg
- epm pack.d/generic-tar.sh: fix PRODUCT extraction for names with dashes (e.g. claude-code)
- epm repack: skip generic-tar for tar files already prepared by pack.d
- epm play sane-katusham247: fix cd after erc --here unpack in pack.d
- epm play pantum: rename driver directory to remove spaces
- epm repack kyodialog: add Conflicts between Phase 5 and Phase 9
- epm repack fplus-upd-ppd/lexmark-upd-ppd: add mutual Conflicts
- epm play common.sh: warn_version_is_not_supported always resets VERSION (fixes --ipfs with vendors that remove old versions)
- epm: add --allow-remove/--allow-erasing option to allow removing conflicting packages
- tests: use --allow-remove in update_versions.sh to handle conflicting packages
- epm repack: extend yaml tar skip to .tar.gz/.tar.bz2/.tar.xz/.tgz, set SUBGENERIC
- epm repack servo: fix binary name (servoshell, not servo)
- epm play git-butler: use VERSION~BUILD format for download URL and repack version
- epm play common.sh: restore ipfs branch in warn_version_is_not_supported
- epm play yandex-browser: use RELEASE for exact URL (fixes IPFS cache lookup)
- epm play git-butler: use VERSION~BUILD format, fallback to AUR if build number missing
- epm play powershell: fix double .rh suffix when RELEASE from app-versions already contains it
- epm play pstube: fix filename pattern (added -linux- component)
- epm play synology-chat: use major version for directory search (fix ~ in version)
- epm play everdo: use direct download URL (getting-started page is gone)
- epm play: fix version format issues in pstube, rocketchat, cuda-z
- epm play alt-sendme: use RELEASE in download URL
- epm play cli-proxy-api-plus: add warn_version_is_not_supported
- epm repack kyodialog: move add_conflicts after common.sh sourcing
- epm play yandex-browser-corporate: use RELEASE for exact URL (fixes IPFS cache lookup)
- epm repack servo: handle both servo and servoshell binary names
- epm repack tabby: rename binary to tabby-ml to avoid conflict with tabby-terminal
- epm play manuskript: fix $version typo to $VERSION
- epm play bcompare: use RELEASE for build number in URL
- epm play freeplane: strip ~upstream from VERSION before URL construction
- epm play smartgit: convert dots to underscores for download URL
- epm play tailscale: use warn_version_is_not_supported, old versions not kept
- epm pack reaper: fix glob to match extracted dir, not tar.xz in cwd
- epm play pcsx2, protonup-qt, wasistlos: use direct GitHub URL when VERSION is known
- epm play kubo: store rc suffix in RELEASE, direct URL with fallback to scraping
- epm play schildichat-desktop: convert _ to - in version for URL, add direct GitHub URL
- epm play ridoclnx: fix URL mask to include build number between VERSION and distro suffix
- epm play metasploit-framework: build direct URL from VERSION+RELEASE, fallback to scraping
- epm repack.d: add add_unirequires for system Qt deps (reqstoplist bypass)
- epm repack.d: ignore specific leaked Qt sonames for bundled Qt packages
- epm play: add adbmanager (GUI tool for managing Android devices via ADB)
- epm play logseq: revert PKGNAME back to lowercase (matches RPM name from pack.d)
- epm play: add ttf-wps-fonts (symbol fonts required by wps-office)
- epm play lenza: fix version check and desktop file (eterbug #18977)
- epm play: added native claude-code-desktop (eterbug #18971)
- epm: is_openssl_enough: check libssl3.so instead of package openssl (eterbug #17865)
- epm play: added kilo (eterbug #19023)
- epm play: added abacus cli (eterbug #19029)
- epm play: added codex-app (eterbug #19031)
- epm play cli-proxy-api-plus: fix mv files & version (eterbug #17865)
- epm play bcompare: add qt6 unirequires (eterbug #17865)

* Mon Apr 06 2026 Vitaly Lipatov <lav@altlinux.ru> 3.64.59-alt1
- epm play: add keyray (keyboard layout auto-switcher)
- epm play.d/common.sh: fix installing explicit version (epm play app=X.Y.Z)
- epm repack.d/common.sh: redirect assure_exists output to stderr to prevent apt output leaking into requires
- epm play: rename aimp to aimp-wine, add native aimp v6 beta
- epm play zen-browser: fix package name (zen -> zen-browser) via repack.d
- epm repack freedownloadmanager: ignore non-critical libtiff.so.5 dependency
- epm repack aksusbd: remove original arch-specific service files on aarch64/armhf
- epm install: use --replacepkgs with --force to prevent rpm duplicates
- epm repack zoom: ignore unbundled Qt6 QML plugins and libQt6Sql dependency
- epm pack.d: remove broken cd after erc --here (flashplayer, kodak, renamemytvseries)
- epm repack.d: rename generic icon.png to product name to avoid conflicts
- epm play gitlab-runner: use versioned S3 URL instead of geo-blocked /latest/
- epm play: add FreeCAD repack (ignore Qt6Graphs), fix scanner-driver-avision pack.d
- epm play rider: fix PKGNAME to match actual package name JetBrains.Rider
- epm repack: fix Rider (ignore musl deps, add JetBrains.Rider symlink), FreeCAD (ignore all Qt6)
- epm repack FreeCAD: fix gtk3 icon path and use broader glob
- epm repack: fix deepseek-desktop icon, limit generic-post icon rename to pixmaps only
- epm repack: fix pdfsam-basic (ignore bundled ffmpeg), lidarr (remap chromaprint dep)
- epm repack lidarr: use subst instead of filter_from_requires for chromaprint
- epm play epsonscan2: use download3.ebz.epson.net, fix pack.d cd after erc --here
- epm play netbeans: switch to GitHub releases (old site is dead)
- epm play vk: mark as legacy to distinguish from vk-messenger
- epm play librewolf: use RELEASE from app-versions instead of probing
- epm play.d/common.sh: get_github_url: try direct URL before API call when no globs
- epm: add Matrix link, update copyright to 2026
- epm play: add yandex-messenger (Wine, Windows exe from official site)
- epm play: add saby (Saby/SBIS desktop application)
- epm repack.d: fix desktop Categories for firefox, firefox-esr, waterfox (Networking;WWW -> Network;WebBrowser)
- epm downgrade: skip redundant update_repo_if_needed when tmp apt config is active
- epm play min: add direct URL for specific version to avoid GitHub API
- epm play telemt: switch to musl, fix binary extraction, add upstreams and systemd unit
- epm play telemt: simplify binary extraction with --here
- eget: strip path components from Content-Disposition filename (RFC 6266)
- eget: fix curl url_get_response mixing headers with binary body
- eget: fix wget2 url_get_response to use --save-headers instead of -S
- eget: add redirect depth limit to url_get_raw_real_url
- epm release_upgrade: lowercase $TO for altlinux-release package name
- epm play: add portmaster2 (Portmaster v2 with predownloaded components)
- epm repack: add mark_config_noreplace(), use for claude-code env.conf
- epm play: add ntfy (push notification service)
- epm play ayugram: switch to rsg245 Arch binary builds (v6.3.10)
- epm play telega: add interception warning to description
- epm-download: use *.* glob to skip extensionless side-effect files like wget-log
- epm repack portmaster: move data/logs from /opt to /var/lib/portmaster
- epm play qwen-code: added vendor directory for fix tree-sitter.wasm (eterbug #18998)
- epm play: added VK Play (eterbug #19004)

* Fri Mar 27 2026 Vitaly Lipatov <lav@altlinux.ru> 3.64.58-alt1
- epm: exclude exact match from package suggestions
- epm play.d/common.sh: fix --latest and --force flags in version check
- epm play.d/common.sh: suppress 'not installed' messages in status checks
- epm play.d/common.sh: suggest --ipfs on download failure
- eget: fix is_sshurl falsely matching file:/path URLs
- eget: fix --check-url for file: directories
- epm play occt: exclude beta versions from version scraping
- erc: add -no-xattrs to unsquashfs to avoid exit code 2 on xattr failures
- epm repack.d/furmark.sh: remove broken empty add_bin_exec_command call
- epm pack.d/lexmark-upd-ppd.sh: remove empty opt/ dir from package
- epm pack.d/ventoy.sh: use rm -f to ignore missing arch-specific files
- epm play bitwig-studio: fix version scraping for two-component versions
- epm repack bitwig-studio: ignore 32-bit deps from BitwigPluginHost-X86-SSE41
- epm play kyodialog: fix pack.d for archive without top-level directory
- epm play: add telega (Telega messenger)
- epm play: add nextcloud-client (Nextcloud desktop sync client)
- epm play: add cursor-agent (Cursor Agent CLI)
- epm play tailscale: switch to official tailscale RPM repo epm repack tailscale: skip tailscaled wrapper if binary not present
- epm play assistant: switch to vendor API for download URLs
- epm play spo-anketa: update to version 1.0.2
- epm play: add freefilesync (folder comparison and synchronization)
- epm play: add kilocode (AI-powered coding CLI tool)
- epm play freeoffice: fix scraping URL
- epm play flameshot: use get_github_url for dynamic RPM asset detection
- epm play bitwig-studio: add version check after scraping epm play refind: default RELEASE to 1 when not specified
- eget: fix cross-domain redirect host in url_get_raw_real_url
- epm info: fix exit code for non-existent packages in apt-rpm
- epm install: skip package suggestions on broken deps (only suggest when package not found)
- epm play: remove openvpn from repo-play-apps.list
- epm repo mirrors: use download.basealt.ru as main basealt mirror, move ftp.basealt.ru to legacy
- epm repo mirrors: show IP address in mirror list
- epm upgrade: use PMTYPE check for apt-specific parallel download
- epm: export eget_backend and eget_options from config to EGET_BACKEND/EGET_OPTIONS
- eget: rework timeout options, add --max-size and --measurements
- eget: remove -n short alias for --measurements
- eget: use timeout(1) for --read-timeout with wget/aria2/axel
- epm removerepo: show command when removing task repo
- epm removerepo: show sed command only with --verbose
- epm packages: fix dpkg output truncated to single line
- epm pack.d: add lowercase symlinks for deb systems where PKGNAME is lowercased
- epm-sh-functions: add DNFCMD variable for correct dnf5 command invocation
- epm repoindex: use dnf5 repo create for dnf5 backend with createrepo_c fallback
- epm-sh-functions: normalize dnf5 backend name to dnf5-rpm
- epm repoindex: always use createrepo_c for dnf5 backend
- epm addrepo/removerepo: check PMTYPE instead of BASEDISTRNAME for ALT dnf5 support
- epm repoindex: handle --init flag for dnf-rpm/dnf5-rpm backends
- epm ipfs: add command to manage IPFS node (start, stop, status)
- epm install: use --name for local-repo to save in sources.list.d
- epm release-upgrade: add Deferred branch support
- epm-sh-backend: use symlinks for apt lists cache in tmp apt dir
- epm: add max fallback contact links
- epm repack.d: ignore false libwebkit2gtk-4.1 dependency from bundled libmsalruntime.so
- epm play: add freecad (3D parametric modeler via AppImage)
- epm play pantum: add new download URL, support Linux Driver naming in pack.d
- epm play hplip-plugin: fix extraction of makeself archive (no subdirectory with --here)
- epm.spec: Require 7-zip instead p7zip for eepm-repack

* Thu Mar 12 2026 Vitaly Lipatov <lav@altlinux.ru> 3.64.57-alt1
- pack.d/yandex-browser-*-codecs-ffmpeg-extra: fix path after erc --here migration
- epm repack: fatal on empty buildroot and missing working directory
- tests/update_versions.sh: use flexible option parsing loop
- make-press-release.sh: read changelog from release tag instead of working tree
- pack.d/*arr: add launcher script, systemd service and user configs
- epm play: add bitdesk
- epm play: add virtualbox to repo-play-apps list
- epm play: add more repo-installed apps to repo-play-apps list
- epm play: add alivecolors to repo-play-apps list
- epm addrepo: always check for duplicate repos even with --force
- epm addrepo: add --disabled and --name options
- epm install: support repo/package syntax for named repos in sources.list.d
- epm update: use $__EPM_APT_REPO_OPTIONS for apt-dpkg

* Wed Mar 11 2026 Vitaly Lipatov <lav@altlinux.ru> 3.64.56-alt1
- epm play karing: fix download URL (replace + with . in version)
- epm play qwen code: upstream fixes releases
- epm-sh-backend: hardlink system apt lists to speed up task install
- epm play: add stl-thumb (3D model thumbnail generator)
- epm repack.d/generic.sh: fix non-executable files in /usr/bin/ instead of fatal
- epm-sh-backend: fix archive/DATE/package install (use current branch)
- epm pack: strip version from PRODUCT when VERSION is already known
- epm play: add f3d (fast and minimalist 3D viewer with raytracing)
- epm: yaml_load_vars: don't overwrite variables when key is missing in yaml
- epm pack.d: add eepm.yaml metadata for tarball-based packages
- epm pack.d/generic-tar.sh: don't overwrite existing eepm.yaml
- epm play reaper: fix RPM group to valid value
- epm install: use BIGTMPDIR for temporary apt indices
- epm play cloudflare-warp: use DEB package on ALT Linux
- epm play: show 'Updating <app> ...' instead of bare app name
- epm play: check for product update during install, not just --update
- epm repack: fix cpio wrapper for systems where cpio is in /bin
- epm play telemt: fix PKGURL for new release format
- epm play cstcadnavigator: fix doubled /download/ in URL
- epm play: skip symlink aliases in app listings
- epm play: add google-chrome alias for chrome
- epm-sh-altlinux-contents-index: show URL when downloading via eget
- epm play rstudio: fix version format and add direct URL for specific versions
- epm play: add ytdownloader (video/audio downloader)
- epm play rstudio: simplify distro detection to deb/rpm package type
- epm play: add lidarr (music library manager)
- epm play: add sonarr (TV series manager)
- epm play: add radarr (movie library manager)
- epm play: add prowlarr (indexer manager)
- epm play: add bazarr (subtitle manager)
- epm-sh-altlinux: add task state diagnostics when packages are unavailable
- pack.d/generic-appimage.sh: extract metadata from .desktop and appdata/metainfo into eepm.yaml
- pack.d/generic-appimage.sh, repack.d: strip -Linux suffix from AppImage product names
- repack.d: add Obsoletes for renamed *-Linux packages, remove obsolete move_file for svg
- epm install: pass URLs directly to repack to preserve download URL for pack scripts
- epm play neovide: use get_github_url, add direct download URL branch
- epm repack metasploit-framework, trueconf: fix missing library dependencies
- epm play readest: add RELEASE support and direct download URL
- epm play realvnc-viewer, realvnc-server: add fallback version for scraping-free install
- epm play chitubox-basic: fix version
- epm play raindrop: remove, Linux is no longer supported by vendor
- pack.d/android-studio: use erc repack instead of extract+pack
- epm play vagrant: switch from broken yandexcloud mirror to releases.hashicorp.com
- epm play freeoffice: fix scraping URL, use installation page with direct links
- eget: add Yandex.Disk public link download support
- epm play satvision: switch to Yandex Disk, split into client and server
- epm play Throne: fix unescaped variables in heredoc and add /usr/bin/Throne symlink
- epm play occt: use www.ocbase.com URL to avoid cross-domain redirect issue
- epm play svp4: use unshare -rn to block network during install, drop xvfb-run dependency
- epm play LevenhukLite: extract archive to /opt, add missing libimagepro.so
- epm repack nsgclient: ignore bundled libappindicator and add libs requires
- epm repack webdavmailrucloud: switch to dotnet-8.0 with --roll-forward Major
- epm repack rlinux: fix unquoted variable checks for xhost and gsettings
- epm repack synology-drive: fix broken env syntax in launch script
- epm play wing: add -r to xargs and error check for version detection
- epm play everdo: add direct download URL for specific version
- repack.d/unigine-*: fix spec path substitution pattern
- epm repack zed: check for zed.desktop before renaming (already fixed upstream)
- epm play eagle: move /opt layout to pack.d script
- epm play liteide: move /opt layout to pack.d script
- epm play openide: move /opt layout to pack.d script
- epm repack: read eepm.yaml metadata directly in spec generator instead of generic.sh

* Mon Mar 02 2026 Vitaly Lipatov <lav@altlinux.ru> 3.64.55-alt1
- epm repack: preserve BuildArch noarch in alien-generated spec
- epm repo mirrors: switch from --options to subcommands CLI style
- epm repo pkgdel: fix glob removing unrelated packages with similar name prefix
- play.d/common.sh: fix PKGNAME lowercasing breaking pack.d lookup on deb systems
- epm play.d/common.sh: is_glibc_enough: add libc6 fallback for Debian-based systems
- epm play: recognize repo-installed apps in --installed and --list-installed
- epm install: forbid package removal in non-interactive mode by default
- epm: pass --no-remove option via EPM_OPTIONS
- epm install: respect --no-remove for dnf and zypper in non-interactive mode
- epm repack: add requires field support from .eepm.yaml
- epm status: check for EPM marker instead of alien in --repacked
- play.d/common.sh: fix get_github_url returning raw JSON on single-line API responses
- epm play qwen-code: use __get_github_download_urls instead of fragile grep
- epm play firefox: strip trailing .0 from version (FTP uses 148.0, not 148.0.0)
- epm play ramus: use gradle wrapper instead of system Gradle 9
- epm play rustdesk: add aarch64 support
- epm repo switch: add assure_root before modifying sources lists
- epm play: add bambustudio (3D slicer by Bambu Lab)
- epm-sh-altlinux-contents-index: use erc --quiet for archive test
- erc: make --quiet suppress 7z output
- erc: fix symlink support in 7z create (-l -> -snl)
- erc: fix duplicate -y flag with 7zz
- epm release-upgrade: add Astra Linux SE support via astra-console-upgrade
- epm repolist: fix for apt-dpkg systems (use $PKGFORMAT instead of hardcoded rpm)
- epm addrepo: support version shortcuts (1.7, 1.8) for Astra Linux
- epm repolist: return non-zero exit code when no repos match filter in verbose mode
- epm repo reset: add Astra Linux support
- epm removerepo: fix 'repo rm all' on Astra Linux
- epm query_file: fix query for broken symlinks
- epm play: add packer (HashiCorp machine image tool)
- epm play: add vagrant (virtualized development environments)
- epm play: add fvm (Flutter Version Management)
- epm play: add chitubox-basic (SLA/DLP/LCD slicer for 3D printing)
- epm play chitubox-basic: add pack script, fix version handling
- epm repack aksusbd: add aarch64, armhf, x86 support
- epm repack.d/common.sh: fix remove_dir failing on dirs with mode 600
- epm repack-deb: fix debian dir detection after alien
- epm repack: workaround cpio < 2.15 bug breaking alien unpack of symlink-only dirs
- epm play mssql-server: select rhel repo version based on mssql year
- epm addrepo: fix glob expansion of [branch] in apt source lines breaking task detection
- erc: fail on incomplete AppImage extraction via 7z, suggest squashfs-tools
- epm play cloudflare-warp: rewrite with multi-distro and aarch64 support
- epm play: added Kodik (eterbug #18914)
- epm play: added blockbench (eterbug #18921)
- epm play: added marktext (eterbug #18922)

* Tue Feb 24 2026 Vitaly Lipatov <lav@altlinux.ru> 3.64.54-alt1
- erc-sh-archive: prefer 7zz (official 7-Zip) over deprecated p7zip
- eget: use nanosecond integer timing in speedtest
- epm repack.d/common.sh: add set_release_suffix() function
- epm play spotify: switch to repository-origin.spotify.com and use direct URL when version is known
- epm repack hiddify: fix CURL_OPENSSL_4 version mismatch with libcurl4-openssl wrapper
- epm full-upgrade: skip flatpak update when no flatpak packages installed
- epm play kyocera-sane: fix download URL (de -> eu domain)
- epm ei: include eepm-full and eepm-command-not-found in self-update
- epm requires: add --debian option to filter non-library package-name deps
- epm repack: pass non-library RPM Requires to DEB when repacking rpm to deb
- epm play mssql-server: fix Astra 1.7 (use ubuntu/18.04, add --repack for Astra)
- pack.d/generic-appimage.sh: fix ELF executables permissions after 7z extraction
- epm repo remove: fix false error when repo is only in sources.list
- eget: support multiple files in EGET_IPFS_DB
- eget: fix missing $CID argument in put_cid_and_url
- eget: fix -N/--timestamping with -O for wget backend
- epm play: restore EPM_IPFS_DB_UPDATE_SKIPPING support
- eget: skip timestamping for empty (0-byte) files in __timestamping_download
- eget: skip timestamping for empty files in curl backend

* Mon Feb 23 2026 Vitaly Lipatov <lav@altlinux.ru> 3.64.53-alt1
- epm repack.d/claude-code*: move env variables to /etc/opt/ config
- epm repack discord: move config path to /etc/opt/discord/
- epm play --list-updates: use bulk version file instead of per-package HTTP requests
- epm play --update all: pre-filter apps using bulk version check
- epm play: split IPFS DB into remote (cached) + local (writable)
- epm repo add: fix tail error and skip sudo for user-writable files
- epm repo list: remove 'task NUMBER' subcommand (use epm repo add --dry-run)
- epm ei: skip unavailable packages in Korinf instead of fatal error
- epm installed: add --help support
- epm-query: is_installed: revert virtual package resolution
- epm play: add shikiwatch launcher script

* Sun Feb 22 2026 Vitaly Lipatov <lav@altlinux.ru> 3.64.52-alt1
- epm play: show message instead of silent exit on unsupported distro
- repack.d/portproton.sh: dropped libd3d from requires
- epm-status: add Astra Linux support
- epm-repack-deb: preserve original deb dependencies during deb -> rpm -> deb repackaging
- epm play.d/refind.sh: set RELEASE=1 when resolving VERSION to fix globbing error
- epm repack.d/webdavmailrucloud.sh: fix create_bin_exec_command renamed to create_exec_file
- epm repack.d/pulsar.sh: fix apm renamed to ppm in new version
- epm pack.d/generic-snap.sh: make usr/share optional for CLI-only snaps
- epm pack.d/teamspeak3-server.sh: add missing pack script for server
- epm play.d/flameshot.sh: set RELEASE=1 when resolving VERSION to fix glob in URL
- epm play.d/sublime-merge.sh: set RELEASE=1 when resolving VERSION to fix glob in URL
- epm play.d/wpsoffice.sh: set RELEASE=1 when resolving VERSION to fix glob in URL
- epm play ungoogled-chromium: update to new release filename format, add aarch64 support
- epm install: add --norecommends option to skip recommended packages
- epm play --update all: fix --update being consumed by the main option parser
- epm repack: fix deb maintainer by setting EMAIL for alien
- epm play mssql-server: fix URL for AstraLinuxSE/1.8
- epm-status: check DSA signature (siggpg) in addition to RSA (sigpgp)
- epm-sh-functions: get_package_type(): add pkg.tar.* support
- epm-sh-install: __epm_repack_if_needed(): don't exec external epm
- epm play.d/common.sh: use /releases/latest API in get_github_url
- epm play mattermost-desktop: use direct URL for known version
- epm play mssql-server: support year selection (2017, 2019, 2022, 2025, preview)
- pack.d/generic-appimage.sh: strip -linux, -stable, -x64 suffixes and fix version regex
- epm play github-desktop: fix PKGNAME to match actual package name
- epm play.d/common.sh: get_github_tag(): fatal on empty version instead of silent return
- epm play hplip-plugin: add openprinting.org fallback when HP site is not accessible
- epm play dbeaver: fix download URLs for new naming scheme
- erc: add -C/--directory/--extract-to/--destination/--outdir to extract to specified directory
- ercat: skip broken files instead of aborting when processing multiple files
- erc: add makeself (.run) archive extraction support
- epm repo list: support extended patterns (|) [abc] \[\]
- epm: add --regexp option for raw regex patterns
- epm-sh-repo: fix __filter_repos_list to preserve spaces in patterns
- epm: is_installed: check virtual packages via whatprovides
- epm: filter_out_installed: treat virtual packages as installed in rpm check
- epm remove: don't escalate to apt if package is truly not installed
- epm installed: add --virtual and --real options, add is_installed_real helper
- epm remove: resolve virtual packages before low level remove
- eget: get_urls: filter out ../ and ./ entries from HTML directory listings
- epm play: added vidbee (eterbug #18908)
- epm play: added readest (eterbug #18910)
- epm play: added alt-sendme (eterbug #18909)
- epm play: added opencode-desktop (eterbug #18907)
- epm play: added cli-proxy-api-plus (eterbug #18903)
- epm play fresh-editor: use constructname, add RELEASE, remove duplicate fresh.sh (fix #569)
- epm play openide: add EAP edition support via epm play openide=eap (fix #458)
- erc: add makeself repack support via extract_makeself_tar
- ercat: return error code on failed files like cat does
- epm pack.d/hplip-plugin.sh: use erc unpack instead of sh --noexec
- epm pack.d/teamspeak3.sh: use erc unpack instead of sh --tar
- epm pack.d/zwcad-viewer.sh: use erc unpack for .run extraction
- epm pack.d/unigine-*: use erc convert instead of convert_makeself_to_tar()
- epm pack.d/unigine-*: fix erc command name (repack, not convert)
- tools_erc: fix ercat path (tools_ercat in eepm context)
- epm play: add cloak-client (censorship circumvention tool)
- epm play: add cloak-server (censorship circumvention tool)
- epm repo list: add "task NUMBER" to show sources.list for girar tasks
- epm repo: add EPM_APT_SOURCES_LIST variable support
- epm repo pkgadd/pkgupdate: add girar task support
- epm play grdcontrol, guardant: quote basename argument to prevent crash on empty input
- epm play bitwig-studio: download with proper .deb filename
- epm repack.d/common.sh: persist ignore_library_path to file across script invocations
- epm play android-studio: use pack script for correct package naming and version detection
- epm-download: use 3 download tries by default

* Thu Feb 19 2026 Vitaly Lipatov <lav@altlinux.ru> 3.64.51-alt1
- epsonscan2: fix JSON item index after API response changed
- epm checkpkg: fallback to digest-only check for packages from other distros
- epm play: added FluffyChat (Matrix messenger)
- epm play: added IPFS Desktop
- epmqf: add missing direct_args flag to fix symlink resolution
- epm play mssql-server: fix Astra 1.7 install (use Ubuntu 18.04 packages)
- epm play mssql-server: fix /var/opt/mssql ownership after install
- epm install: use AUR helpers (yay, paru, pikaur, trizen) before makepkg fallback
- epm ei: add missing direct_args flag to fix --list option
- epm play flameshot: fix syntax error (duplicate ;;)
- epm full-upgrade: fix epm version check (redirect only stderr)
- epm release-upgrade: skip altlinux-release install when branding package owns /etc/altlinux-release
- epm repack claude-code: pass TMPDIR as CLAUDE_CODE_TMPDIR
- epm full-upgrade: use sudocmd for stplr upgrade
- epm repo list: add deb822 .sources format support
- epm repo: add deb822 enable/disable/remove support for apt-dpkg
- epm install: add --update option to run update before install
- epm: remove epm-Install, reimplement via install --update
- epm sf: validate compressed contents_index files before use
- epm packages/list: separate plain list from list with descriptions
- epm play: add qms-lib (internet speed and quality testing tool)
- epm play qms-speedtest: rename from qms-lib, rename binary to qms-speedtest
- epm mark: add __epm_exclude_apply/restore helpers for temporary hold
- epm upgrade/downgrade: add --exclude option to skip packages
- epm play: add cfspeedtest (CLI for speed.cloudflare.com)
- epm install: update apt cache after repo restore in repo/pkg syntax
- epm play: added opencode (eterbug #18889)
- epm play ventoy: fix patch apply (eterbug #18888)
- epm play: added qoder (eterbug #18885)
- epm play: added kiro-ide (eterbug #18883)
- epm ql: passing a $quiet flag from `epm ql` to `ercat` tool
- epm play: added zotero (eterbug #18895)
- epm download: fix command exit code
- epm play: added enpass (eterbug #18899)
- epm play: added gemini-cli (eterbug #18898)
- epm play: added qwen-code (eterbug #18897)
- epm repack wps-office-cn: add provides wps-office
- epm repo mirrors --speedtest: show URL in live output
- epm requires: fix filtering of .so deps with symbol versions
- epm release-upgrade: fix Rocky Linux upgrade to use target version URL
- epm release_upgrade: pass -y to dnf upgrade when running in non-interactive mode
- epm play xray-core: add Xray-core proxy platform
- epm repoenable/disable: handle multiple matches
- epm play mssql-tools: fix packages for Astra 1.7, add Astra 1.8 support
- epm repack.d/generic-post.sh: sync forbidden paths with filesystem package
- epm-sh-backend: use temporary APT directory for repo/package install
- epm repack: fix system path removal and add missing common paths
- epm play sing-box: add sing-box universal proxy platform
- epm-sh-backend: extract reusable temporary APT directory functions
- epm install/upgrade/download/downgrade: use temporary APT directory for tasks
- epm play: add telemt (MTProxy server for Telegram)
- epm-sh-functions: remove_on_exit: don't check file existence
- epm repo addkey: use mktemp -u to avoid eget conflict with existing file
- epm play: use mktemp -u for IPFS DB download, drop eget --force
- epm addrepo: add Copr repository support (copr/owner/project)
- epm removerepo: add Copr repository support (copr/owner/project)
- epm-sh-backend: add copr/owner/project/package install syntax
- epm play openvpn: use epm repo add copr/ syntax
- epm: fix read from /dev/tty when it is not available
- epm-sh-backend: use apt.conf file instead of -o command-line options
- epm-kernel_update: pass APT_CONFIG for temporary repo to update-kernel
- epm play: added WPS Office dictionaries
- epm repack wps-office-dicts.sh: use common provide wps-office to require

* Tue Feb 10 2026 Vitaly Lipatov <lav@altlinux.ru> 3.64.50-alt1
- epm play: fix false positive detection of apps with BASEPKGNAME
- epm-download: fix regex to match https:// URLs
- epm-print: add epm-config subcommand to show config variables
- epm-repolist: add --regex option and help, remove task detection
- epm-removerepo: use --regex for patterns, return 0 when repo not found
- epm-install-alt: use helper functions, fix task repo removal iteration
- epm-list: add 'epm list TASK' to list packages from ALT task
- epm: fix config loading path, make --verbose override quiet
- epm: support --short with --version in any order
- epm list: add --programs option
- erc: add extract_appimage() with --appimage-offset support
- epm-full_upgrade: add --no-stplr option
- epm-full_upgrade: fix --no-epm-update-check description
- epm play: add mediamtx media server
- epm: set_sudo: check /dev/tty instead of isatty2 for password prompt
- epm: fix running via symlink from another directory
- epm repack kyodialog: allow system libQt5
- epm-play: add --force to eget for IPFS DB download
- epm-repack-rpm: add --keep-version to alien to preserve original release
- epm repack: fix CVE: validate YAML output before eval and do safe parsing
- epm pack.d: use erc unpack for squashfs extraction
- epm play qsp-classic: fix download URL format (remove v prefix)
- epm-repack: support pkg.tar.zst (new ArchLinux format)
- distr_info: use pkg.tar.zst for ArchLinux/Manjaro
- epm play: added Hytale Launcher (eterbug #18799)
- epm prescription switch-to-nvidia: added lib for DLSS support (eterbug #18811)
- epm play: added Stacer (eterbug #18829)
- epm play: added flameshot (eterbug #18832)
- epm play: added fresh-editor (eterbug #18777)
- epm play: added Google Antigravity (eterbug #18837)
- epm play: added anilabxmax (eterbug #18798)
- epm play mailspring: added dependency to libcurl-openssl (eterbug #18852)
- epm play: replace vkteams with vkworkspace support
- epm play max: fix pkgurl (eterbug #18860)
- distr_info: add AlterOS support (yum-rpm)
- epm play pfusp: update to 2.2.2
- epm play trainchinese: add TrainChinese Chinese learning application
- epm pack winbox: fix version for beta releases (4.0beta47 -> 4.0~beta47)
- epm requires: filter out lib requires with symbol versions
- epm play revpdf: add Privacy-First PDF Editor
- epm play fresh: add terminal text editor
- epm play codex: add play/pack/repack
- epm play kodak-i2000: add i2620 driver
- epm repack pantum: move sane drivers to /usr/lib64
- epm repack pfusp: move sane drivers to /usr/lib64
- epm pack katusha-m247-sc: use /usr/lib64/sane
- epm pack xerox-spl-driver: use /usr/lib64/sane
- epm repack kodak-i11xx: add sane path repack
- epm repack kodak-i2000: add sane path repack
- epm repack brave: drop com.brave.Browser desktop file
- epm play: add flameshot
- epm play: add spo-anketa
- serv: add is-active/is-running command
- epm update: analyze apt-get errors and show recommendations
- epm play: add happ
- epm play: add stirling-pdf
- epm download --url: fix for non-installed packages
- epm repo set: preserve current mirror when switching branches
- epm repack: skip forbidden requires check when no specific repack script
- epm play: add thincast-client
- epm repack pantum: remove duplicate multiarch path handling
- epm play: add obs-studio-plugin-distroav
- epm repack synology-drive: remove obsolete deb path handling
- epm: skip reading stdin for commands with direct_args
- epm pack.d/virtualbox-extpack: derive BASENAME from tarball name
- epm release-upgrade: check /etc/altlinux-release for conflicts too
- epm mark: fix dnf5 mark commands (user/dependency instead of install/remove)
- epm whatprovides: add --installed option with --short support
- epm query: fall back to provides when direct package query fails
- epm query: fix dpkg virtual package query printing bogus output
- epm whatprovides: fix --installed for dpkg via apt-cache showpkg
- epm play fresh: fix play script
- epm play tabby: rename to tabby-terminal
- epm desktop: add de=variant support (kde=small, xfce=minimal)
- epm-install-alt: handle kernel-image-* packages via update-kernel
- epm play: add tabby
- epm repack.d/common.sh: add add_obsoletes function
- epm-Install: call epm_install instead of duplicating its logic
- epm play qsp-classic: convert ~ to - in URL for pre-release versions
- epm play tixati: use RELEASE from app-versions for URL
- epm repomirrors: add ALT Linux mirror database (--list and --speedtest support)
- epm repofix: use mirror database from epm-repomirrors
- epm repofix: remove hardcoded mirror list, rewrite __subst_with_repo_url via epm-repomirrors
- epm removerepo: comment lines in sources.list.d instead of deleting
- epm addrepo: uncomment lines in sources.list.d if exists
- epm repoenable: return error when nothing to uncomment for ^rpm patterns
- eepm.spec: add eepm-full subpackage with optional dependencies
- epm repack claude-code: disable update notifications
- epm play claude-code: add latest channel support
- epm play max: update for new package structure
- epm play max: rename max-qt to max-wine, add obsoletes for migration
- epm: add proxy settings support in config
- epm install: install selected package from suggestions
- epm play: install selected app from suggestions
- epm install: fix recursive call to use epm_install_names
- epm: localize fzf prompts for package/app selection
- epm install: add aur/package support for Arch Linux
- epm assure: add AUR fallback for Arch Linux, remove assure_exist_arch
- epm-sh-functions: confirm: read from /dev/tty, add confirm_yes function
- epm removerepo: fix order to delete from sources.list before disabling
- epm repo list: add --disabled, --regexp alias, refactor options parsing
- epm info: support file path to show owning package info
- epm install: decouple from epm-repack, centralize repack-if-needed logic
- epm-install-alt: warn instead of fatal for --nodeps with local repo
- eepm.conf: add allow_repack_install and allow_thirdparty_install settings
- epm mark: resolve virtual packages before marking
- serv: fix --user support for journalctl and systemctl status checks
- epm play: added Throne (eterbug #18873)

* Fri Jan 09 2026 Vitaly Lipatov <lav@altlinux.ru> 3.64.49-alt1
- epm repack freeplane: ignore libjawt.so
- epm play: fix --installed check to return correct exit code
- epm play aksusbd: add new version (10.21)
- epm play.d/common.sh: is_installed_by_play: add BASEPKGNAME fallback check
- epm play: add teamspeak3-server
- epm-sh-functions: support md5, sha1, sha512 checksums
- epm play: add dorion (Discord alternative client)
- epm play: add chatmcp (AI chat client with MCP)
- epm remove: add backend:package syntax support
- epm play claude-code: add wrapper with env vars
- epm play chatmcp: need glibc 2.34 or above
- serv: auto daemon-reload before start/restart/reload
- serv log: show from end, support -f for follow
- epm play: add trilium (personal knowledge base)
- epm play: add steamcmd (Steam console client)
- epm repack dbeaver-ce: remove non-Linux JNA libs and java-openjdk dependency (ALT bug 57446)
- epm play trilium: switch to TriliumNext/Trilium repo (Notes archived)
- epm play meridius: use get_github_url to skip prereleases
- epm play.d/common.sh: add --print-url support, use fetch_url for GitHub API
- epm play: add --print-url option
- epm play --update: respect hold mark on packages
- set_sudo: check /dev/tty instead of stdin for password prompts
- epm play: add windsurf (AI-powered code editor)
- epm play: add standard-notes (encrypted notes app)
- epm play sunshine: switch from Fedora COPR to GitHub releases
- fish completion: add checksystem, create-fake, desktop, moo, optimize commands
- epm play onescript-engine: switch to GitHub, add pack.d for 2.0+
- epm play: add linkmeter-cli (network speed testing tool)
- epm play: add sublime-merge (Git client)
- epm play: add smartgit (Git GUI client)
- epm play: add Gittyup (Git GUI client)
- epm play: add Guitar (Git GUI client)
- epm play: add git-butler (GitButler Git client)
- epm repack.d: remove manual requires for add_electron_deps/add_chromium_deps
- epm repack.d/generic*: fix /usr/share/pixmaps checking
- epm install: suggest similar packages via fzf when package not found
- epm play: split wasistlos from whatsapp
- epm repack wasistlos: fixes
- epm play: add fuzzy search suggestions for unknown apps
- epm search: add backend:package syntax support
- epm play: add --search option for searching apps by name or description
- epm: add epmps alias for epm play --search
- epm play.d/common.sh: add --print-url support
- epm info: add --requires/--provides/--conflicts/--obsoletes/--recommends/--suggests/--changelog options
- epm info: show help when called without arguments
- epm info: add --whatdepends and --whatprovides options
- epm play spravki-bk: add SHA256 checksum verification
- many fixes and security fixes
- epm desktop: fix list --json
- epm desktop: add list-installed command
- update embedded erc, eget, estrlist
- epm-sh-functions: add SSH URL support to is_url (host:/path)

* Fri Dec 26 2025 Vitaly Lipatov <lav@altlinux.ru> 3.64.48-alt1
- repack.d: ignore optional Qt shim libs in Chromium browsers
- repack.d: fix add_conflicts quoting in chromium-gost-stable
- play/repack: fix yandex-browser codecs for corporate and beta
- epm repack freeplane: ignore libjawt.so in freeplane
- epm play r7-office-organizer-pro: fix package mask, add ALT Linux support
- epm play winbox: use --latest to get single URL
- epm play kyodialog-phase5: fix PKGNAME

* Thu Dec 25 2025 Vitaly Lipatov <lav@altlinux.ru> 3.64.47-alt1
- epm repack: move add_libs_requires to generic-post.sh, add stop_libs_requires
- epm repack: add metasploit-framework
- repack.d: add claude-code-webui
- epm repack synology-drive: ignore require libnautilus-extension.so.1
- epm play: add --available-version option
- play.d/code.sh: add OpenSSL 3 and WebKit2GTK 4.1 checks for version 1.107+
- repack.d/generic-post.sh: remove temp .eepm_ignore_lib_requires file
- epm provides: add support for libraries and binaries
- play.d: add separate yandex-browser-corporate script
- epm full-upgrade: fix arguments lost after epm self-update restart
- play.d/weasis: use native rpm package on rpm-based systems
- parse_json_value: add --inscript to prevent stdin consumption
- play yandex-browser codecs: check browser is installed before detecting version
- play code: fallback to 1.106.3 if OpenSSL 3 or WebKit 4.1 not available

* Tue Dec 23 2025 Vitaly Lipatov <lav@altlinux.ru> 3.64.46-alt1
- epm pack: add support for pack tarball without version with default pack rule
- epm repack.d/: use install_file instead of eget
- epm play: add servo
- epm play: add kodak-i11xx
- epm repack.d/common.sh install_file(): add support for dir/ as destination
- epm-repack: always use symlink for copy file to tmp dir
- epm play: add avision scanner driver
- epm-repack-rpm: don't mix tmpdir
- eget:add EGET_WGET_OPTIONS, EGET_CURL_OPTIONS, EGET_ARIA2_OPTIONS EGET_AXEL_OPTIONS
- etc/reqstoplist.list: forbid using system libQt6 library
- epm-sh-functions: print_sha256sum(): implement checksum checking
- epm pack: check checksum if applicable
- epm play: add claude-code
- epm play: add ocenaudio (eterbug #18748)
- epm play: add claude-desktop
- epm play wps-office: improve conflicts
- epm play.d/common.sh: make info() print to stderr
- epm tool json --get-json-value: add helper to fetch JSON value from URL
- epm play sunshine: use API instead of HTML page (fix Anubis block)
- epm play: fix viber
- epm repack: added pkg.tar repack support (eterbug #18743)
- epm repack: centralize fix_chrome_sandbox and app-update.yml removal in add_electron_deps/add_chromium_deps
- epm repack: move add_libs_requires to generic-post.sh, add stop_libs_requires
- epm repack: remove redundant fix_chrome_sandbox calls
- epm repack: use add_electron_deps for Electron apps
- epm repack vk-calls: add Qt5 dependencies
- epm: add dryrun to EPM_OPTIONS for propagation to subcommands
- epm repack nekoray/ventoy/whatsie: add Qt5 dependencies
- epm repo add: fix empty lines and silent grep
- epm db: add new command for database operations (check/fix)
- epm db locked: add command to check package database lock status
- epm install: add 123456/pkg and task/123456/pkg formats for installing packages from tasks
- epm play: fix devtoys
- epm pack 64Gram: fix tarball name parsing
- epm-repack-rpm: skip package name check with --force
- pack.d/Telegram: fix version separator in package name
- epm play: add claude-code-webui
- epm play: add metasploit-framework
- epm install: fix infinite recursion with unrecognized repo/package format

* Tue Dec 16 2025 Vitaly Lipatov <lav@altlinux.ru> 3.64.45-alt1
- epm: improve pacman and yay support
- epm: print comment about parallel when run with --parallel only
- epm repack: add check for extra deps with reqstoplist.list
- epm play/repack synology-drive: update
- epm repack r7-office: remove extra deps on libQt5*
- epm changelog: improve support for deb systems
- epm changelog: add support for remove packages for yum/dnf
- epm-sh-altlinux-contents-index: rewrite downloading
- epm clean --direct: remove also all caches and downloaded lists
- epm play vkteams: fix requires
- epm play kompas3d: switch to stable
- epm play manuskript: fix repack (eterbug #17865)
- epm play epsonscan2: fix download; fix repack (eterbug #17865)
- epm play everdo: upstream switched from deb to AppImage
- epm play: fix install errors for many apps
- epm play: add wifiman (eterbug #18732)
- epm repack chromium-gost-stable: try remove conflict with a chromium package provided chromium-gost
- epm play schildichat-desktop: fix download (eterbug #17865)

* Wed Dec 10 2025 Vitaly Lipatov <lav@altlinux.ru> 3.64.44-alt1
- epm download: rewrite alt part
- epm: add --parallel option for install/upgrade/downgrade
- epm download: implement downloading via multiple file downloading
- epm --parallel: use aria2 by default if it is installed
- epm: improve eget backend detection
- epm downgrade: always remove /etc/apt/preferences on error
- epm play rudesktop: fix service name
- epm release-upgrade: fix for c10f2/c10f3
- epm play: add bconf100
- epm qf: don't parse args, fatal if the command is not found in PATH
- epm install: fix parse error, don't check url and pathes
- epm desktop: full refactoring
- epm remove: add --force support for dpkg
- epm play r7-office-organizer: enable repack
- epm play r7-office-organizer-pro: enable repack
- epm play r7-office: enable repack
- epm-sh-altlinux-contents-index: add direct contents_index downloading support
- epm repo set: restore repo if failed
- epm play winbox: replace url (eterbug #17865)
- epm repo: add ximper deferred DEVEL & BETA (eterbug #18734)

* Tue Dec 09 2025 Vitaly Lipatov <lav@altlinux.ru> 3.64.43-alt1
- epm list --upgradable: clear output
- epm install: fix always use local repo mode
- epm install: use local repo on ALT Atomic only
- epm: add commit command
- epm install: add info about epm commit
- epm: allow slash in pkg names
- epm repo add: fix stplr
- epm search: add epm play output only for native package sources
- epm download: fix typo
- epm pack katusha-m247-sc: add patool install
- epm repo switch: add --help, --list
- epm repo add: add support for altlinux.space (foregejo rpm) repo
- epm full-upgrade: add ALT Atomic support
- epm install: fatal when --nodeps with apm
- epm-install: add repo/pkgname, archive/YYYY-MM-DD/pkgname
- epm full upgrade: use epm install archive/date/package
- epm downgrade: add support for archive/YYYY-MM-DD and archive/YYYY-MM-DD/package
- epm-reposave: try_change_alt_repo(): fatal if save is failed
- epm repack rudesktop: cleanup and fix run of the service
- epm repo add: add check if url is accessible
- epm-clean: skip for apm package manager
- epm release-upgrade: stop using on ALT Atomic
- epm status: check for disttag on alt to check if original
- epm ei: don't check for distr version
- epm update: reenable checking latest eepm version in Korinf if allowed
- epm full-upgrade: update eepm from Korinf firstly if allowed

* Thu Dec 04 2025 Vitaly Lipatov <lav@altlinux.ru> 3.64.42-alt1
- epm play realvnc-server, realvnc-viewer: allow direct downloading
- epm desktop: add xfce.json
- epm-downgrade: make gap in priority number
- epm repack android-studio: add libbsd.so.0 requires
- epm play freeoffice: direct downloading by version
- epm play weboots: fix downloading
- epm repack cascadeur: add note about libbz2.so.1.0
- epm play: add bcompare
- epm pack: add support for full path to pack script
- epm-policy: allow print source list if run without args
- epm repack davinci-resolve: add MIME type support and desktop integration, launch fix
- epm play: added ahk_x11 (eterbug #18723)
- epm query-package: pass args directly
- epm repack opera-stable: fix for new dir name
- epm print: add filesize verb, add get_filesize function
- epm install: add --direct support to install package with rpm only
- epm install: add workaround for 2Gb files (on ALT), add fatal for 4Gb rpm packages
- epm repopkg: skip pkg checking
- epm-install: install packages files via local repo and apm on ALT Atomic
- epm repack wps-office: rename wpsoffice.sh to wps-office.sh and add chinese version
- epm play svp4: added xvfb-run for installer work (eterbug #17865)

* Mon Nov 24 2025 Vitaly Lipatov <lav@altlinux.ru> 3.64.41-alt1
- epm play: add ferdium
- epm repack yandexmusic: add conflict to yandex-music
- epm: install and pack zsh completion for serv
- epm repack mssql-server.sh: fix su -p using
- eget: drop extra spaces before and after URL
- epm play: add manuskript
- epm play kyodialog: update URL, add support for install by URL
- epm repack freedownloadmanager: fix requires
- epm play wpsoffice-cn: use wps-office-cn package name
- serv: add --user param (eterbug #18650)
- epm play: add cadoodle

* Mon Nov 17 2025 Vitaly Lipatov <lav@altlinux.ru> 3.64.40-alt1
- epm play trueconf: fix version for downloading
- spec: don't pack rpmbbasefix on non alt systems

* Mon Nov 17 2025 Vitaly Lipatov <lav@altlinux.ru> 3.64.39-alt1
- epm whatprovides: allow work with path
- epm repack.d/common-chromium-browser.sh: add provides /usr/bin/x-www-browser for browsers
- epm desktop: update DE json's (eterbug #17617)
- epm-repack-deb: make symlink if possible, fix repack
- epm-repack: fix repack .Appimage and .snap on deb platforms
- epm-play: fix to support low case package names on deb based systems
- epm status: fix --thirdparty and --repacked status on deb systems
- epm play: count thirdparty packages on deb systems for --list
- epm-play: package list refactoring
- epm play: add unreal-engine-stub (download and unpack Unreal Engine manually)
- add stplr support
- epm: add alias refresh for update command
- epm: add apm support
- epm repack: EPM_REPACK_SCRIPT will override repack rule (eterbug #18445)
- epm install: install task package using task:package (eterbug #18647)
- epm play popcorn time: added openssl3 check
- epm repack spravki-bk: fixes
- epm play max: replace appimage to deb and rpm (eterbug #18399)
- epm install: allow short form for target backends
- epm: add ALT Atomic support
- epm repack max: add conflict to MAX, add MAX alias
- epm check: add rpm --rebuilddb
- epm: add repo support for stplr
- epm download: fix EPM_BACKEND handling for alt
- epm repack lunacy: fixes
- epm: add function name to missed handles
- epm play minecraft-launcher: libcurl-openssl already in the repo
- epm play wps-office-cn: update configuration scripts and fix desktop file categories
- epm play wps-office-cn: small cleanup
- epm set_sudo: use sudo if sudo and doas installed (eterbug #17987)
- epm status: fixes for --original and --thirdparty (trueconf issue)

* Fri Nov 07 2025 Vitaly Lipatov <lav@altlinux.ru> 3.64.38-alt1
- epm: load configs from /etc/eepm/conf.d/*.conf too
- epm pack/repack: add sha256sum output for input files
- epm play mincraft-launcher: add libcurl4-openssl to fix start
- epm play remotedesktopmanager: fix app start
- epm play: add karing
- epm repack: added ability to choise version and release (eterbug #18445)
- epm play: added ramus (eterbug #18659)
- epm play librewolf: use direct link
- epm play: use telegram 4.5.1 for glibc 2.28 or lower
- epm play: add satvision
- epm play: add onescript-engine
- epm-repack-rpm: make symlink to tmp dir instead of copying
- epm-status: hide error on missed package
- epm pack: add unreal-engine

* Fri Oct 31 2025 Vitaly Lipatov <lav@altlinux.ru> 3.64.37-alt1
- epm play netbeans: fix downloading
- serv: initialize sudo just before command run
- serv: add zsh autocompletion (eterbug #18610) (#497)
- epm play: add remotedesktopmanager (eterbug #18617) (#500)
- epm repofix: cleanup repo change list
- epm play yandex-browser-codecs: download codecs for browser version (eterbug #18556)
- epm play: add devtoys (eterbug #18616)
- epm play: yandex-music: fix start on GNOME (eterbug #18600)
- epm play wps-office-cn: use official site for download (eterbug #18614)
- epm play: add resilio-sync (eterbug #18634)
- epm play: add --list-updates (eterbug #18624)
- epm play: add podman-desktop (eterbug #18636)
- eepm.conf: add entry about EPM_BACKEND
- epm-install: improve backends list, fix dnf5 support
- epm play aksusbd: update to 10.14
- epm full-upgrade: place remove-old-kernel after update-kernel
- epm play: add gosuslugi-plugin (eterbug #18643)
- epm play rudesktop: add arch in pkgtype (eterbug #17865)
- epm play r7-office-organizer-pro: fix pkg mask (eterbug #17865)
- epm play kyodialog: use russian site to download driver (eterbug #17865)
- epm play freeplane: fix download (eterbug #17865)
- epm play angie: add p11 into supported list (eterbug #17865)
- epm play: add cloudflare-warp (eterbug #18648)
- epm prescription wine: install zenity or kdialog for winetricks
- epm play: add sbis-plugin (eterbug #18649)
- epm play svp4: fix install (eterbug #17865)

* Tue Oct 14 2025 Vitaly Lipatov <lav@altlinux.ru> 3.64.36-alt1
- epm repack: clean arch build info files (#482)
- epm play codium: direct download by version
- epm prescription i586-fix: update for all RHEL compatible distro
- epm play: added RenameMyTVSeries (eterbug #18588) (#486)
- epm play yandex-music: replace repacked client to official client (eterbug #18600) (#489)
- epm play: add GitHub Desktop (#490)
- epm play telegram: update icons path (eterbug #17865) (#483)
- po: update russian translation
- epm status --original: return false for unsupported distro
- epm repack: forbid repack for original and already repacked packages (ALT bug 56355)
- epm play: added stub for DaVinci Resolve (#487)
- epm play popcorn-time: fix PKGURL (eterbug #17865) (#485)
- epm play: added ascon-kompas3d (eterbug #18603) (#491)
- epm play elyprismlauncher: skip version for install (fix issue #493)
- epm repack bitrix24: use external ffmpeg
- epm plau: updated RustRover download path (#494)
- epm play trueconf: always install latest version
- epm play: add grdcontrol (eterbug #18608) (#495)

* Sun Sep 21 2025 Vitaly Lipatov <lav@altlinux.ru> 3.64.35-alt1
- epm play: added rats-search (Rats on The Boat) (etebug #18547)
- epm play trueconf: fixed install on P11 (eterbug #18545)
- epm play: added google earth (eterbug #18538)
- epm play torrserver: added forget chmod
- epm search: don't output info line in a search results (eterbug #18537)
- epm play alivecolors: allow general install for rpm/deb
- epm-kernel_update: added limine support
- epm play persepolis: fix download
- epm play: add spravki-bk (#480)
- epm play yandex-browser: update codecs using vendor script (eterbug #18556) (#478)
- add UBLinux support (#479)

* Wed Aug 27 2025 Vitaly Lipatov <lav@altlinux.ru> 3.64.34-alt1
- distr_info: fix version for LinuxMint
- epm play: add pdfsam-basic (eterbug #18459)
- repack.d/generic-post.sh: add /usr/share/mime/icons to exclude
- epm play: added geforce-infinity (eterbug #18494)
- epm play: added qsp-classic (eterbug #18485)
- epm play: added q-spider (eterbug #18485)
- epm play lenza: added glibc version check
- epm play: added torrserver (eterbug #18509)
- epm play upscayl: use get_github_url and drop FIXME (eterbug #18508)
- epm play: added max (eterbug #18399)
- epm prescription i586-fix: drop libnss-fallback from install list
- epm play: added windows max version (eterbug #18399)
- epm play: add firefox-esr

* Sun Jul 20 2025 Vitaly Lipatov <lav@altlinux.ru> 3.64.33-alt1
- epm repo change: add support for datacenter, truenetwork, msu mirrors
- epm play portproton: fix download link (eterbug #18388)
- epm prescription switch-to-nvidia: added --clean argument
- epm prescription switch-to-nouveau: added --clean argument
- epm prescription waydroid: added --clean argument
- epm play: added ElyPrismLauncher (eterbug #18405)
- epm pack generic-snap: fix version for rpm (eterbug #17865)
- epm play vivaldi: fix download (eterbug #17865)
- epm repack freedownloadmanager: restore libsqlite plugin
- epm repack jellyfin: remove sudoers, add polkit rule instead (eterbug #18411)
- epm play freeplane: fix getting version (eterbug #17865)
- epm play netbeans: fix download (eterbug #17865)
- epm play clash-verge, fbreader, gitkraken, simplex, sunshine, vkcalls: add notification about libssl3 (eterbug #17865)
- epm pack, repack jetbrains-toolbox: fix install (eterbug #17865)
- epm play: add kyodialog-phase5 (eterbug #18400) epm repack kyodialog: add support for phase-5 (eterbug #18400)
- epm pack: add 1c-universal (eterbug #18280)

* Sat Jul 05 2025 Vitaly Lipatov <lav@altlinux.ru> 3.64.32-alt1
- git repack localsend: fix package version
- epm play master-pdf-editor: download directly if version is known
- epm repo index: add support for --sign [--default-key=NN] (fix issue 296)
- epm play teamspeak: fix beta version support
- epm play tixati: fix downloading version, use direct link
- epm play wpsoffice: fix text display in non-GTK environments
- epm play: added AFFiNE (eterbug #18345)
- epm play packet-tracer: fix text display in non-GTK environments
- epm repack zwcad-viewer: fix Qt requires
- epm repack bitrix24: fix Qt requires
- epm repack zoom: fix Qt requires
- epm play: add betaflight-configurator
- epm play: added rlinux (eterbug #18361)
- epm desktop: restore metapackage's support; add kde; fix postin/postun message (eterbug #17617)
- epm play madcad: fix alt sisyphus install (eterbug #17558)
- epm play: added Lens (eterbug #18378)
- epm prescription switch-to-nvidia: fix shebang (eterbug #18373)
- epm prescription switch-to-nvidia: blacklist nova too (eterbug #18373)
- bash_completion: fix bash < v.4 support (eterbug #18367)
- bash_completion,zsh_completion: fix epmq* command's completion for new installed packages (eterbug #18367)
- bash_completion: cleanup code; fix -y completion (eterbug #18367)
- zsh_completion: fix -y completion (eterbug #18367)
- epm prescription: added blacklist-kvm (eterbug #18372)
- epm play: add vintasoft-web-twain-service
- epm play common.sh: still use version after warn_version_is_not_supported if ipfs is using
- epm repack: fix path to eepm.yaml with metainfo
- epm pack: generic-tar.sh: improve version splitting
- epm play: improve winbox downloading
- epm play opera: vendor doesn't support custom version
- epm play vivaldi: allow direct downloading, add warning about custom version
- epm prescription waydroid: drop init on install (eterbug #18386)
- epm pack davinci-resolve: fix dependencies; add repack for Studio (eterbug #18117)

* Tue Jun 03 2025 Vitaly Lipatov <lav@altlinux.ru> 3.64.31-alt1
- epm play cascadeur: update to 2025.1.2, cleanup requires
- epm update: update zwcad-viewer download url
- erc: fix path to unpacked archives
- epm play: added muffon (eterbug #18317)
- epm play sferum: abandoned by upstream, removed
- epm play: use https where possible
- epm play: added Lenza (eterbug #18324)
- epm play telegram: fix beta (prerelease) install and update
- epm play virtualbox-extpack: always use version of the installed virtualbox
- epm: unset BASH_ENV after HOME is changed

* Mon May 26 2025 Vitaly Lipatov <lav@altlinux.ru> 3.64.30-alt1
- epm play: fix status on error
- epm play aksusbd: add service restart after upgrade
- epm play anydesk: update to support newest versions
- epm play: update mssql server install for new distros
- epm print: allow use field/arch/version/release/name for foreign package
- epm play: add warp-terminal
- epm play: add teams-for-linux
- epm repack freedownloadmanager: drop sql deps
- epm play anytype: fix download url
- epm play rstudio: fix getting download url
- epm play: update rupost urls
- epm play freeplane: fix latest version
- epm play wpsoffice-cn: fix version getting
- epm play wpsoffice: fix version getting
- epm pack katusha: fix unpacking
- epm repack ayugram: add conflict with ayugram-desktop
- epm play: update nomachine version
- eget: don't hide errors on list
- erc: add support for repack zip->tar with 7z
- epm play: repack dangerous assisant package (disable scripts and provides)
- epm play hplip-plugin: fix downloading
- epm play: add Murglar-Desktop

* Thu May 22 2025 Vitaly Lipatov <lav@altlinux.ru> 3.64.29-alt1
- epm play hiddify: up required glibc to 2.34
- distr_info: detect ALT Sisyphus as Sisyphus
- epm play: add missed warn_version_is_not_supported for snap source
- epm play common.sh: don't get latest version twice for IPFS
- epm play: add blender
- epm-install-alt: fixed parsing of module names and kernel flavors (eterbug #18303)
- epm play openide: get latest stable version from the main page
- epm play: add cnijfilter2
- epm play aksusbd: updated to 10.13
- epm ungoogled-chromium: drop old glibc support (by upstream), download directly (IPFS compatible)
- epm play: added ventoy (eterbug #18304)
- epm update: run dnf makecache
- epm-repoindex: update for dnf
- add missed dnf5-support
- epm prescription waydroid: fix binder_linux load
- erc: add squashfs support
- erc: unpack exe to subdir, add dll unpacking support
- epm repo change: don't call repofix before --list

* Sat May 17 2025 Vitaly Lipatov <lav@altlinux.ru> 3.64.28-alt1
- epm play common.sh: rewrite get_github_tag() to fix prerelease handling
- epm play hiddify: allow use prerelease
- epm play occt: add checking for glibc 2.34 or above
- epm-release-upgrade: update kernel to 6.12 for p11 upgrade
- epm repack Telegram.sh: add telegram provides
- epm play wpsoffice: separate to cn and global version (eterbug #17812)
- epm play: added brew (eterbug #18290)
- epm play wpsoffice: drop qt4 dependency  (eterbug #17812)
- epm repack code.sh: fix linking
- epm play: add JetBrains.Rider
- epm play: add Goland
- epm play: add RustRover
- epm play: add RubyMine
- epm play: add DataGrip
- epm play: add SMath Studio
- init fish completion
- epm repack: move root files to /opt/productdir
- epm downgrade: add archive YYYY-MM-DD support before packages
- epm play: added Prism Launcher (eterbug #18292)
- epm play: added PolyMC (eterbug #18292)
- epm play code: update open source replacements (ALT bug 53834)
- epm play: add pulsar
- epm play: add localsend
- epm play: add jellyfin-server (eterbug #18293)
- epm play: add jellyfin-web (eterbug #18293)
- epm play: add deepseek-desktop
- epm prescription switch-to-nouveau: rewrite (eterbug #18297)
- epm prescription switch-to-nvidia: drop blacklist from switch to nouveau (eterbug #18297)
- epm prescription wine: fix install on 32 bit system
- erc-sh-archive: Use 7za only if there is no 7z (eterbug #18296)
- epm-release_upgrade: run epm fix if epm upgrade is failed
- epm repack.d/common.sh: fix remove_file for wildcard
- epm play vkteams: switch to deb package epm repack vkteams: drop Qt plugins depend on missed libs

* Mon May 05 2025 Vitaly Lipatov <lav@altlinux.ru> 3.64.27-alt1
- epm repo set: add confirm, improve checking
- epm play: add clash-verge
- epm play wine: add message about 32 bit packages
- epm play occt: improve (eterbug #18266)
- epm play: add freedownloadmanager (eterbug #18282)
- epm play: add fplus-upd-ppd (eterbug #18278)
- epm prescription switch-to-nvidia: apply fixes for proper Wayland, CUDA, and sleep functionality (eterbug #18286)
- epm play: drop skype

* Tue Apr 29 2025 Vitaly Lipatov <lav@altlinux.ru> 3.64.26-alt1
- epm play tabby: fix download for x86_64 (eterbug #17865)
- epm play rememberthemilk: fix download & description (eterbug #17865)
- epm play levenhuklite: fix download (eterbug #17865)
- epm play sunshine: Use version from developer copr and fix boost name on p10 (eterbug #17913)
- epm play obs-linuxbrowser: replace soversion according to the new libobs version (eterbug #18264)
- epm install/upgrade: enable apt debug when --debug
- epm update: enable fetching debugging when --debug
- epm play wpsoffice: allow old 11.x versions, fix run on systems with old libstdc++  (eterbug #17812)
- epm play: added OCCT (eterbug #18266)
- epm-addrepo: use set_sudo to ask passwd
- epm repack: pack dbeaver icon
- epm play occt: disable autoupdate and returned forget play script (eterbug #18266)
- epm play rudesktop: fix package name logic and URL handling
- epm-repack-rpm: add support --debug for alien using
- epm repo change: add --list
- eepm.spec: add cpio require to eepm-repack
- epm repack: updated icon paths for Nekoray and added categories to the .desktop file
- epm play: add zlibrary
- epm play: add tailscale (eterbug #18275)
- epm play: add openide
- epm play: add v2rayn

* Fri Apr 11 2025 Vitaly Lipatov <lav@altlinux.ru> 3.64.25-alt1
- epm removerepo: fix autoimports removing
- epm-check_updated_repo: make touch apt lists compatible with update-kernel checking
- epm prescription: fix all scripts for optimized listing
- epm play cursor: update to new download scheme
- epm play jetbrains-toolbox: use get_jetbrains_pkgurl()
- epm pack Telegram: add symbolic icons
- epm-repoindex: add path to RPMS.addon support
- epm repack zed.sh: fix desktop file name
- epm pack 64Gram: fix for GNOME Dock

* Sun Apr 06 2025 Vitaly Lipatov <lav@altlinux.ru> 3.64.24-alt1
- epm repack DJV2: fix executable run
- epm-download: don't treat args ?some= as wildcard
- epm play packet-tracer: add all available versions
- epm play: added Windscribe (eterbug #18250)
- epm play common.sh: snap_get_pkgurl(): use print info --debian-arch
- epm play: use --distro-arch/--debian-arch instead of arch cases
- epm play: add forticlient_vpn and forticlient
- epm repack common.sh: fix skipping in add_bin_*_command()

* Sat Apr 05 2025 Vitaly Lipatov <lav@altlinux.ru> 3.64.23-alt1
- eget: fix get real filename for redirects with tags
- epm play rstudio: add support for p10/c10
- epm play: add gigaide
- epm-addrepo: add ximper
- revert "epm-addrepo: don't use apt-repo as callback anymore"
- epm play myoffice: use latest version from vendor (etebug #18228)
- epm play: add android-studio
- epm repack ArmorPaint: add icon
- epm play: warn_version_is_not_supported() now set VERSION=*
- epm play firefox: fix getting first stable release
- epm play teamspeak: they keep all releases, so remove warn_version_is_not_supported
- epm repack common.sh: override links in and_bin_*_command, skipping relative links
- epm play: add cstcadnavigator
- epm pack Telegram: fix icon name

* Sun Mar 30 2025 Vitaly Lipatov <lav@altlinux.ru> 3.64.21-alt1
- epm play tabby: add repack (eterbug #18217)
- eget: fix left args

* Sun Mar 30 2025 Vitaly Lipatov <lav@altlinux.ru> 3.64.20-alt1
- epm play: add tabby (eterbug #18217)
- epm play: add LM-Studio (eterbug #18215)
- epm play: add headscale (eterbug #18220)
- set_sudo: allow sudo dialog if only stdout is not tty
- epm prescription i586-fix: check for installable only nvidia packages
- epm-status: allow epm install --simulate with password sudo
- epm play common.sh: add hack for hplip-plugin
- epm play hplip-plugin: add support for new hplip-plugin download

* Wed Mar 26 2025 Vitaly Lipatov <lav@altlinux.ru> 3.64.19-alt1
- epm play rupost: fix PKGNAME
- epm play common.sh: add check for missed PKGNAME
- epm play heroic-games-launcher: fix URL
- epm play: improve speed for --list
- epm play: use improved --list on all rpm based distro
- epm play teamspeak3: fix version
- epm play: add simplex (eterbug #18196)

* Sat Mar 22 2025 Vitaly Lipatov <lav@altlinux.ru> 3.64.18-alt1
- unpack tar.bz2 archives using tar (eterbug #17830)
- distr_info: add SberOS support
- epm repo change: fix changing from eterfund.org
- epm play virtualbox-extpack: update tarball name since 7.1.0
- add epm repo importgpg - import gpg key to package manager
- epm repo addkey: rewritten for alt
- epm play angie: update
- epm play okular-csp: restore sign use for alt
- epm play trueconf: update
- epm play: rewrite listing to improve listing

* Thu Mar 20 2025 Vitaly Lipatov <lav@altlinux.ru> 3.64.17-alt1
- epm play: fix list only for the arch
- epm repo add: return support for sisyphus/Sisyphus
- epm play: update okular-csp
- epm play firefox: update url
- epm repack CLion: fix overpacking
- epm repack min.sh: hack for install on separated /opt
- epm autoremove --direct: fix args handling
- epm play nomachine: add install support
- epm play: rename zen-browser package to zen-browser, improve repacking
- epm play vinteo.desktop: fix version detection

* Wed Mar 19 2025 Vitaly Lipatov <lav@altlinux.ru> 3.64.16-alt1
- epm play whatsapp: move to WasIstLos upstream and wasistlos package name
- epm play: add whatsie
- epm-repolist: fix result code for list without grep
- epm-removerepo: fix removing all repos, cleanup
- epm repack generic.sh: fix quotes
- epm repack generic-default.sh: fix desktop file checking

* Tue Mar 18 2025 Vitaly Lipatov <lav@altlinux.ru> 3.64.15-alt1
- epm play winbox: use new original icon
- epm repack vkteams: drop libsqlite.so.0 require
- epm repack: add create_exec_file and use it
- epm repack vkteams: prevent install local desktop file
- epm play discord: use url as written in IPFS db
- epm repack pureref: fix desktop file
- epm repack common.sh: add get_desktop_value()
- epm repack generic-post.sh: add some post checking with warnings
- epm repack common.sh: install_file(): overwrite target links
- epm play common.sh: add comment about --latest
- epm pack appimage: add support for AppDir instead of squashfs-root
- epm play: fix tsukimi
- epm repack: small webex improvements
- epm repack webots: fix repacking
- epm repack generic.sh: don't drop quotes anymore
- epm play: speedup --list and --list-all (eterbug #17418)

* Sun Mar 16 2025 Vitaly Lipatov <lav@altlinux.ru> 3.64.14-alt1
- epm-removerepo: fix task removing
- epm play sunshine: replace libappindicator3 to libayatana-appindicator3 (eterbug #18131)
- epm play: add gdlauncher (eterbug #18127)
- epm play ungoogled-chromium: update url
- epm repo list: allow search by full line
- epm-addrepo: add AstraLinux 1.8 support
- epm-addrepo: don't use apt-repo as callback anymore
- epm play: add pureref (eterbug #18140)
- epm play chrome-remote-desktop: fix work (eterbug #18144)

* Wed Mar 12 2025 Vitaly Lipatov <lav@altlinux.ru> 3.64.13-alt1
- epm-install: add support for install task by URL
- epm-requires: skip or in requires
- epm-release-upgrade: add support for ROSA/13
- epm-repofix: don't restore repo sign
- distr_info: fix alt c10* branch detection
- epm-removerepo: fix all removing
- epm-addrepo: rewrite alt repo setting
- epm play: add furmark (eterbug #18119)
- epm play discord: disable autoupdate and add epm config file (eterbug #18120)
- epm repolist: move to wildcard support
- epm-repolist: fix repo list return code
- epm-repo: fixes and improvements
- epm play: add tixati (eterbug #18121)

* Mon Mar 10 2025 Vitaly Lipatov <lav@altlinux.ru> 3.64.12-alt1
- epm repo remove: add support for archived task
- epm-addrepo: get real url before add (old apt doesn't support redirects)
- epm-addrepo: implement task repo via full url
- epm desktop: add initial budgie support
- epm-remove: use hi level removing with any error on low level (closes #236)
- epm play svp4: Drop bundled pythonqt for avoid dependency on python 3.8 (eterbug #18111)
- epm play: add salutejazz (eterbug #18100)
- epm: add --full option
- epm-addrepo: add epm repo add archive sisyphus support
- rewrite repo related code and remove apt-repo using
- epm-removerepo: improve removing
- epm-repolist: add regexp support

* Wed Mar 05 2025 Vitaly Lipatov <lav@altlinux.ru> 3.64.11-alt1
- distr_info: fix OSnovaLinux name
- epm play t1client: update packages' URL
- epm play myoffice: fix url search mask (eterbug #17865)
- epm play: added zen-browser (eterbug #18085)
- epm repack: add ArmorPaint support
- epm: play added firefox (thx @pechenovv for waterfox) (eterbug #17838)
- epm repack.d/generic-default.sh: move to /opt any one dir archive
- epm: Add set_alt_alternatives for all browsers (eterbug #18085)
- epm play common: add get_github_release_info to retrieve GitHub release information (eterbug #18094)
- epm play: added netbird

* Wed Feb 19 2025 Vitaly Lipatov <lav@altlinux.ru> 3.64.10-alt1
- epm-release_upgrade: improvements for p11
- epm play pantum: fix download link (eterbug #18054)
- epm play freeoffice: fix url search mask (eterbug #17865)
- epm play onlyoffice: fix install with rpmbuild (eterbug #17982)
- epm update --content-index: fix rsync install (eterbug #17634)

* Wed Feb 12 2025 Vitaly Lipatov <lav@altlinux.ru> 3.64.9-alt1
- epm-addrepo: fix add Deffered repo
- distr_info: skip dnf requre
- epm pack skypeforlinux.sh: fix unsquashfs install
- po: improve messages
- epm-install: fix prefix parsing

* Sat Feb 08 2025 Vitaly Lipatov <lav@altlinux.ru> 3.64.8-alt1
- pack: ayugram: fix non-binding application to .desktop file in the GNOME Wayland session
- epm prescription wine: improve wow64 build for non ALT systems
- epm play libsciter-gtk: fix lib path and rename (ALT bug: 52924)
- epm play: rudesktop move to opt (eterbug #18004)
- epm-policy: add fatal for yum
- epm play mailspring: replace eget to get_github_url (eterbug #18012)
- epm repack vkteams: remove image format jp2 support (was via obsoleted libjasper)

* Sat Feb 01 2025 Vitaly Lipatov <lav@altlinux.ru> 3.64.7-alt1
- epm play: add deltachat (eterbug #17964)
- epm repack anytype: fix install (eterbug #17865)
- epm repack geogebra-classic: remove python3 deps (eterbug #17865)
- epm pack: fix install [typo]  (eterbug #17865)
- epm play: added refind (eterbug #17963)
- epm play reaper: fix getting version (eterbug #17953)
- epm play wpsoffice: use new cn version (eterbug #17952)
- epm play sunshine: added udev rule, systemd service and fix work on wayland (eterbug #17913)
- epm play mattermost-desktop: dont install rc versions (eterbug #17911)
- epm pack teamspeak3: pack libwebp.so.6 to teamspeak for fix install on RedOS (eterbug #17822)
- epm install: transform package_manager:package_name to EPM_BACKEND value (eterbug #17511)
- epm play naps2: fix pkgurl (eterbug #17910)
- epm play sunshine: use libminiupnpc abi from system (eterbug #17913)
- bash & zsh completion: add path support for epmi (eterbug #17968)
- epm play skype: fix install; move to snap (eterbug #17865)
- epm play ridoclnx: fix download (eterbug #17865)
- epm repack lithium: fix install (eterbug #17865)
- epm play common: rename get_github_version to get_github_url
- epm repack min: add bin exec (eterbug #17865)
- epm repack cascadeur: fix install (eterbug #17865)
- epm play rustdesk: fix install (eterbug #17865)
- epm play: added yandex-disk-indicator (eterbug #17976)
- epm play: hiddify: improved speed of version query (thnx @pechenovv)
- epm play: rename teamspeak5 to simple teamspeak (eterbug #17980)
- epm play skype: add forgotten pack (eterbug #17865)
- epm play: nekoray: fix icon
- epm play: add xppen (eterbug #17981)
- epm-autoremove: add eopkg support
- add pisi package manager support (for Turkish distro PisiLinux)
- add Pardus support (Turkish Debian based distro)
- epm play: added libsciter-gtk.so for rustdesk (eterbug #17989)
- epm update: fix getting package list (eterbug #17995)
- epm-sh-functions: print distr name/version in every error message
- distr_info: fix dnf5 detection

* Sat Jan 11 2025 Vitaly Lipatov <lav@altlinux.ru> 3.64.6-alt1
- epm: play added svp4 (eterbug #17842)
- epm status --third-party: fix on rosa and mos (eterbug #17860)
- distr_info: and Uncom, MSVSphere to package manager detection
- epm play duplicati: always download deb package (eterbug #17955)
- distr_info: improve support for Debian based distro

* Tue Dec 17 2024 Vitaly Lipatov <lav@altlinux.ru> 3.64.5-alt1
- distr_info: fix VENDOR_ID for fedora like
- distr_info: fix for ALT c8
- epm play docker-desktop: added note about enable rootless
- eget: fix bug with IPFS handling
- epm play: added moonlight (eterbug #17912)

* Tue Dec 10 2024 Vitaly Lipatov <lav@altlinux.ru> 3.64.4-alt1
- epm status: fix typo (eterbug #17865)
- epm play cnrdrvcups-ufr2: fix download link (eterbug #17865)
- epm play schildichat-desktop: fix download method; add version support (eterbug #17865)
- epm repack tsukimi: fix png, xml download link  (eterbug #17865)
- epm play yucca: fix getting version (eterbug #17865)

* Tue Dec 10 2024 Vitaly Lipatov <lav@altlinux.ru> 3.64.3-alt1
- epm status: add UncomOS support (eterbug #17885)
- epm status: add Ubuntu support (eterbug #17885)
- epm status: add Debian support (eterbug #17885)
- epm play: add the --ipfs flag to the help message
- bash and zsh completion update
- epm play freeoffice: drop year from PKGNAME (eterbug #17849)
- eget: added --trust-server-names to wget and curl (eterbug #17842)
- eget: have_end_slash added support to php? url style
- eget: added --output-dir option (eterbug #17899)
- eget: fix download name on using curl backend (eterbug #17899)
- revert "eget: use curl by default"
- EGET_BACKEND: add support for abs path to the command
- epm-repack-rpm: don't pack /usr/share/icons

* Thu Dec 05 2024 Vitaly Lipatov <lav@altlinux.ru> 3.64.2-alt1
- fix options order for dnf5
- distr_info: use alt vendor instead of altlinux
- eget: use curl by default
- epm: fix EGET_BACKEND handling
- epm-install-apt-dpkg: use dpkg directly when --force-overwrite
- added dnf5-rpm package manager support

* Mon Dec 02 2024 Vitaly Lipatov <lav@altlinux.ru> 3.64.1-alt1
- epm play onlyoffice: fix icon file duplicate warning (eterbug #17832)
- epm prescription i586-fix: check package installable before install it (etebug #17831)
- epm play ngrok: added armhf aarch64 to SUPPORTEDARCHES (eterbug #17702)
- epm play waterfox: fix PKGURL and VERSION (eterbug #17830)
- epm play: add webex (eterbug #17843)
- epm pack --list drop bashism
- epm prescription --list-all: fix Unknown option --list-all (eterbug #17857)
- epm play spotify: fix download and run (eterbug #17856)
- epm repack steam: fix repack from deb (eterbug #17850)
- epm play waydroid: fix install (eterbug #17553)
- epm kernel-update --check-run-kernel: fix for p11 kernel suffix (eterbug #17826)
- epm play winbox: use native winbox4 instead windows winbox3 (eterbug #17844)
- epm:  Fixed disclosure of variables if there is no gettext (eterbug #17278)
- epm-search_file:  Fixed disclosure of variables (eterbug #17278)
- epm desktop: add metapackage's support (eterbug #17617)
- epm desktop: no longer copies/modifies files (eterbug #17617)
- epm desktop: add postin/postun support (eterbug #17617)
- epm status: fix Rosa and MOS detection (eterbug #17860)
- epm status: added --supported argument
- bin/epm-sh-functions echog: don't use eval_gettext for empty strings
- epm play common: fix is_pkg_enough function (eterbug #17865)
- epm status: fix Rosa and MOS detection again
- epm install: fix if used nix package manager
- epm play cursor: fix download link (eterbug #17865)
- epm play epson-printer-utility: fix download link (eterbug #17865)
- epm play epsonscan2[-non-free-plugin]: fix download link (eterbug #17865)
- epm play lycheeslicer: fix download link (eterbug #17865)
- epm play mailruagent: drop closed app (eterbug #17865)
- epm repack radicle: remove orphaned bin links (eterbug #17865)
- epm play: add radicle-httpd (eterbug #17865)
- epm play slack: fix download link; fix launch (eterbug #17865)
- epm play vinteo.desktop: fix getting version; fix package name (eterbug #17865)
- epm play youtube-music: add arm support; fix x86_64 AppImage download (eterbug #17865)
- revert "get_libs_requires: avoid libs spam (eterbug #17815)"
- epm-sh-functions: add set_backend function (eterbug #17511)
- epm install: transform package_manager:package_name to EPM_BACKEND value
- revert "epm install: transform package_manager:package_name to EPM_BACKEND value"
- epm play: use base epm version for get ipfs db

* Sat Nov 09 2024 Vitaly Lipatov <lav@altlinux.ru> 3.64.0-alt1
- epm play --update: drop App is not installed warning
- epm play: add sunshine
- /bin/epm-packages: show proper list of installed packages, check package status instead of desired action (eterbug#17932)
- epm play: nekoray: fix version troubles
- epm play: add min
- epm full-upgrade: fix --no-flatpak option (eterbug #17308)
- repack.d: add wildcard support to ignore_lib_requires (eterbug #17320)
- epm: fix --help argument (eterbug #17319)
- epm play: add gradle (eterbug #17332)
- epm play: add levenhuklite (eterbug #17332)
- epm repo: add dnf support to epm repo del (eterbug #17353)
- epm play: add Citrix Secure Access Client (eterbug #17364)
- epm play: add madcad (eterbug #17374)
- bash_completion/eepm: add commands to complete (eterbug #17251)
- epm play: add Simplenote-linux (eterbug #17493)
- epm play nwjs-ffmpeg-prebuilt: add version support (eterbug #17494)
- epm play yandex-browser: install nwjs-ffmpeg-prebuilt instead used update-ffmpeg (eterbug #17494)
- epm repofix: fix regex pattern (eterbug #17440)
- zsh_completion/eepm: add all commands (eterbug #17426)
- epm play: add naps2 (eterbug #17358)
- epm play: add tsukimi (eterbug #17376)
- epm repack freeoffice: force use 7z (eterbug #17401)
- epm pack: add list argument (eterbug #17417)
- epm play: add losless-cut (eterbug #17355)
- add_unirequires: add 32 bit libs support (eterbug #17360)
- epm play: add ROSA and MOS dependency to S4A and update ALT dependency and move this to opt (eterbug #17360)
- epm status: Add RedOS support (eterbug #17411)
- epm play: dont update packages from RedOS repository
- epm status: Add Rosa Fresh support (eterbug #17411)
- epm play: dont update packages from Rosa Fresh repository
- epm status: Add MOS Desktop support (eterbug #17411)
- epm play: dont update packages from MOS Desktop repository
- epm play: fix figma deb package link and add pacman package (eterbug #17399)
- epm repack: dont detect requires for Full AppImage bundle
- epm play: add ProtonUp-Qt (eterbug #17377)
- drop closed apps (icq,yandex-chats and yuzu)
- epm release-upgrade: fix apt-conf with p11 upgrade (eterbug #17440)
- epm tool: fix typo in help (eterbug #17424)
- epm play: add xeoma (eterbug #17431)
- epm play: add yucca (eterbug #17437)
- epm play: add Heroic Games Launcher (eterbug #17510)
- epm play: add --latest argument (eterbug #17408)
- epm play opera: fix ffmpeg codecs (eterbug #17509)
- epm full-upgrade: check epm update (eterbug #17354)
- epm play: add persepolis (eterbug #17504)
- epm release-upgrade: fix sisyphus to p11
- eget: fix ipfs_diag_timeout
- epm play switch-to-nvidia: use fbdev wherever possible (eterbug #17500)
- epm play --list: dont show packages from repo (eterbug #17527)
- epm play: add winbox (eterbug #17528)
- epm status: Add Fedora support (eterbug #17527)
- epm play: dont update packages from Fedora repository
- epm-list: fix missed quote
- epm set_sudo: added support for doas (eterbug #17459)
- epm play: add podman-enable-rootless prescription (eterbug #17356)
- epm play: add workaround for bwrap (eterbug #17394)
- epm play: move bwrap-fix to separate prescription
- epm prescription gcc-multilib: fix description
- epm play common.sh: check applications' version by major epm version
- epm: hide extra requires
- add initial ru.po and po file
- switch-to-nvidia.sh: add missed OR
- eepm.spec: install ru.mo file (enable translation)
- epm play: add zwcad-viewer (eterbug #17529)
- epm play: remove hardcoded version from simplenote
- epm play madcad: fix pymadcad dependency (eterbug #17558)
- epm update-kernel: add arguments to manage kernel parametrs (eterbug #17553)
- epm update-kernel: add --used-kflavour argument for print kernel flavour
- epm update-kernel: add --check-run-kernel argument
- epm play: add waydroid prescription (eterbug #17553)
- epm play: fix tsukimi (eterbug #17547)
- epm play: add zed (autored by @pechenovv) (eterbug #17578)
- epm play: add goofcord
- epm play: remove alien.sh
- epm-mark: fix is_wildcard using
- epm fix arguments show (eterbug #17278)
- add-kernel-options: fixed adding if GRUB_CMDLINE_LINUX_DEFAULT in double quotes (eterbug #17553)
- tools_erc: update to erc 1.1.3
- add epm create-fake command (eterbug #17597)
- epm, epm-install: added --force-overwrite option (eterbug #17603)
- epm-repoindex: add support for dir without arch component
- distr_info: add RockyLinux support
- epm play bitwig-studio: fix install (eterbug #17605)
- epm: inform about missed epm-play package
- epm-prescription: use epm-play-common for common functions
- prescription.d: call epm prescription instead of epm play
- move play.d/wine to prescription.d
- epm-install: use sandbox as root during install to avoid warnings (eterbug #17685)
- epm-install: fix --force-overwrite not working, add this option to help (eterbug #17603)
- epm play: add faststone-image-viewer(eterbug #17695)
- epm install: stop on install non-existent file
- epm-autoremove: show help on any system
- epm-check: add /sys and /proc owners workaround (see ALT bug 43533)
- epm-upgrade: add /sys and /proc owners workaround (see ALT bug 43533)
- epm play: add ngrok (eterbug #17697)
- epm play: add freetube (eterbug #17696)
- epm repack: fix ignore_lib_requires (eterbug #17610)
- epm repack: add libraries provided to ignored libraries (eterbug #17610)
- epm play flatpak: fix for plasma 6 (eterbug #17720)
- epm play snap_get_pkgurl: add multiarch support (eterbug #17702)
- epm play lithium: fix desktop file (eterbug #17706)
- epm play get_github_version: replace curl to eget
- epm play add get_github_tag function (eterbug #17728)
- epm repack: add crossover (eterbug #17729)
- epm play: add mssql-server-fts (eterbug #17762)
- epm: add desktop manager (eterbug #17617)
- epm play wpsoffice: drop /etc/xdg directory (eterbug #17771)
- epm play: add bastyon (eterbug #17772)
- epm play common: remove quotes for multiple values (eterbug #17776)
- epmp switch-to-nvidia.sh: added support for new KFLAVOUR
- epm play librewolf: replace url and add latest version from vendor (eterbug #17816)
- epm repo set: dont delete all repos if repo list is empty (eterbug #17788)
- get_libs_requires: avoid libs spam (eterbug #17815)
- epm play wpsoffice: parse version from vendor (eterbug #17812)
- epm play wpsoffice: fix skin center in system with icu>=71.1 (eterbug #17812)
- epm repack common: add wildcard support to remove_file (eterbug #17812)
- epm play trueconf: fix download link for p11 (eterbug #17809)
- epm play pycharm: fix bin link (eterbug #17808)
- epm [remove, install]: new flag: manual_requires
- epm play: add fbreader (eterbug #17797)
- epm play flatpak: Do not use bwrap-fix if bubblewrap build with priv_mode=none (eterbug #17394)
- epm update-kernel --check-run-kernel: fix for new kflavour
- epm play waydroid: migrate to epm update-kernel functions
- epm play switch-to-nvidia: migrate to epm update-kernel functions (eterbug #17826)
- epm repack generic: fatal if no executable binaries found (eterbug #17820)
- epm play teamspeak3: parse version from vendor (eterbug #17822)
- epm play teamspeak5: parse version from vendor (eterbug #17822)
- distr_info: use major version only for RHEL compat distros

* Wed Aug 07 2024 Vitaly Lipatov <lav@altlinux.ru> 3.62.13-alt1
- distr_info: add MSVSphere and AlterOS support
- epm-epm_install: install epm-play if needed
- epm play: add xerox-spl-driver (eterbug #17548)
- epm play: add schildichat-desktop (eterbug #17565)
- epm play rstudio: fix install (eterbug #17589)

* Tue Jul 23 2024 Vitaly Lipatov <lav@altlinux.ru> 3.62.12-alt1
- epm play: add ayugram
- epm play: add waterfox
- fix memory allocations in switch-to-nvidia.sh
- update switch-to-nvidia.sh
- epm repo change: call repofix before

* Wed Jul 10 2024 Vitaly Lipatov <lav@altlinux.ru> 3.62.11-alt1
- epm play lunacy: use snap if glibc is too old
- add base Redox support
- eget: use ipfs.io instead of cloudflare
- eget: use timeout 20s for response checking, only one try by default

* Sun Jun 23 2024 Vitaly Lipatov <lav@altlinux.ru> 3.62.10-alt1
- epm play: add hiddify
- epm play: fix nekoray
- epm play: fix hiddify
- epm play: add anilibrix
- epm print: fix shortname on deb systems
- eget: don't add duplicate URL with the same CID
- eget: get latest CID entry from IPFS_DB
- eget: add EGET_IPFS_FORCE_LOAD enables downloading ever if the target is exists in IPFS DB
- epm play trueconf: update source urls
- epm play: add libgtkglext to anydesk dependency (eterbug #17334)
- epm play: add sane-katusham247 (eterbug #17332)
- epm play: add s4a (eterbug #17346)
- epm play: fix guardant PKGURL in deb systems (eterbug #17340)
- epm play switch-to-nvidia: add libxnvctrl0 and i586-libnvidia-ml (eterbug #17333)
- epm play switch-to-nvidia: use modprobe -r for unload nouveau
- epm play: add cups-drivers-katusham247 (eterbug #17332)
- epm play: add Firestorm Viewer for Open Simulator (eterbug #17325)
- epm play: add Firestorm Viewer for Second Life (eterbug #17325)
- epm play: add alteroffice (eterbug #17332)
- epm play: fix far2l-portable install (eterbug #17322)
- epm play: fix radicle install (eterbug #17322)
- epm repack far2l-portable: fix desktop file, bin command (eterbug #17322)

* Mon May 06 2024 Vitaly Lipatov <lav@altlinux.ru> 3.62.9-alt1
- epm play: add everdo
- epm query_file: use realpath to dir (workaround against usrmerge)
- epm generic-default: improve link creation, desktop fixing, chrome-sandbox detection
- epm repack freeplane: fix path
- epm repack: add hiddify support
- epm play: add arduino-ide (eterbug #17318)
- epm pack davinci-resolve: removed problematic libs
- epm repack: fix unigine-heaven executable link
- epm repack postmaster: fix exec script
- epm repack microsoft-edge-*.sh: skip missed libs
- epm repack rupost-desktop: fix link issue
- epm play chrome: set warn_version_is_not_supported
- epm download: add workaround for args (particularly, ?viasf=1) in downloaded files

* Wed May 01 2024 Vitaly Lipatov <lav@altlinux.ru> 3.62.8-alt1
- epm play: add --no-sandbox to raindrop (eterbug #17298)
- epm-upgrade: do usrmerge only when real epm upgrade
- add translate keywords to po/Makefile (eterbug #17278)
- add new functions for translate
- epm full-upgrade: fix --no-flatpak option (eterbug #17308)
- epm repack duplicati.sh: drop unneeded python things
- epm repack geogebra-classic: skip using ALT only macro when eepm-rpm-rebuild is used
- epm repack common.sh: improve error about missed target
- epm play rstudio: fix URL
- epm repack atom: drop unneeded python rules

* Tue Apr 30 2024 Vitaly Lipatov <lav@altlinux.ru> 3.62.7-alt1
- epm play: use snap name for downloading snap (not rpm package name)
- bash completion update (eterbug #17251)
- epm play: install xdg-desktop-portal backends for flatpak (eterbug #17245)
- epm-download: allow install a few packages by mask (improve heuristic)
- epm play anydesk: update for new upstream package placement
- epm play: rename NotepadNext and OrcaSlicer to lower character registry
- epm play notepad-next: allow set version
- epm list --available: use cached list for --short, don't fallback to package manager with --direct
- epm-check_updated_repo: use epm_vardir, not /var/lib/rpm
- bash_completion/eepm: use epm list --quiet --short --direct instead of direct using /var/lib/eepm/available-packages
- epm play yandex-browser: fix RedOS case
- epm upgrade: move upgrade to usrmerged filesystem to epm upgrade
- epm: use set_sudo before store_output to fix sudo with password issue

* Thu Apr 25 2024 Vitaly Lipatov <lav@altlinux.ru> 3.62.6-alt1
- epm play switch-to-nvidia: remove libGLUT and  libGLU, translate output console into English
- epm play: add Trezor Suite
- epm repack.d/common.sh: always set SUID for chrome-sandbox (ignore userns)
- epm-update: improve message about repo update errors
- epm-repack-rpm: fix packing links to dirs
- epm play: add yougile
- epm play: add nekoray
- epm play: add yandex-telemost (eterbug #17210)
- epm status: implement support for --installed package version checking
- epm print: add enough package command to check if needed version is installed (use epm status --installed instead of)
- epm full-upgrade: add support for usrmerge (filesystem 3.1)
- epm play: add lexmark-upd-ppd (eterbug #17268)
- epm play: add bellsoft-java11-full (eterbug #17289)
- epm play: add Anytype (eterbug #17279)
- epm play.d/okular-csp.sh: allow install on ALT Sisyphus
- epm play: use universal script for repacking snaps
- epm play: added add_bin_exec_command to generic-default.sh (eterbug #17248)
- epm packages: add --last argument (eterbug #17253)
- epm packages: changed sort order from most to least in --sort argument
- epm packages: fix working of argument --sort with argument --short
- epm full-upgrade: run epm play --update on all systems
- eget: fix header quoting issue

* Thu Apr 18 2024 Vitaly Lipatov <lav@altlinux.ru> 3.62.5-alt1
- epm prescription: add gcc-multilib
- epm repack apache-netbeans: add /usr/bin/javac require
- epm play: add --upgrade as alias for --update
- epm upgrade: use upgrade for dnf/yum instead of distro-sync
- epm play: allow enable ipfs in eepm.conf
- epm full-upgrade: add --ipfs support for epm play
- epm play cascadeur: add several versions to install
- epm play yandex-browser: force unversioned install, add redos support
- eget: add pinata.cloud ipfs gateway, disable local Brave ipfs instance
- eget: use only selected ipfs gateway when EGET_IPFS_GATEWAY is set
- epm repack.d/common.sh: make fatal on missed target bin
- epm repack.d/common.sh: add support for some source /opt/dir in move_to_opt
- epm play balena-etcher: add direct downloading, use deb only
- distr_info: fix vendor distro name for RedOS
- distr_info: add UOS support
- epm play switch-to-pipewire: added install mode
- epm play: add mts-link-desktop (eterbug #17254)
- epm play: add Vesktop (eterbug #17255)
- epm play: add OrcaSlicer (eterbug #17261)
- epm play gitkraken: fix libc req; bin file not found (eterbug #17262)
- epm play: add radicle (eterbug #17267)

* Sun Apr 14 2024 Vitaly Lipatov <lav@altlinux.ru> 3.62.4-alt1
- epm pack.d common: add eget()
- epm: improve hack for install by provides
- epm release-upgrade/downgrade: update supported ALT branches
- epm download: add epm clean to fix downloading when the package already in the cache
- epm play: disabled atom: official sunset on December 15, 2022
- epm play brave: allow direct downloading
- epm play joplin: switch to the project site, get latest stable version
- epm ei: update eepm-repack if it is installed

* Thu Apr 11 2024 Vitaly Lipatov <lav@altlinux.ru> 3.62.3-alt1
- epm pack Telegram: download icons from IPFS
- epm pack 64Gram: download icons from IPFS
- epm-addrepo: add to rewrite p1?/p? and c1?f?/c?f? without apt-repo
- epm-repofix: rewrite, update for p11/c10f?
- epm-sh-functions: don't warning about sudo

* Tue Apr 09 2024 Vitaly Lipatov <lav@altlinux.ru> 3.62.2-alt1
- eget: fix get response 404 from CloudFlare via range 0-0 downloading (#1)
- epm-repack subpackage: require eepm-rpm-build for ALT and /usr/bin/rpm-build for other distros
- epm-repopkg: fix missed closing square bracket
- introduce try_assure_exists() and use it
- epm-repack-rpm: rewrite rpm-build checking (try install eepm-rpmbuild firstly)
- epm pack, repack: add Davinci-resolve
- epm repack: add checking for tarball name in packrules.list
- epm: check PATH on any systems, add warning if sudo is used
- add esu man page
- update CMDSHELL to use SHELL if env is missed
- epm play: fix far2l download
- epm play pstube: enable, fix downloading latest version
- epm-download: replace spaces in downloaded filenames with -
- epm play: added penpot-desktop
- epm play common.sh: add url support to snap_get_pkgurl
- epm-repack-rpm: drop /usr/share/icons/gnome dirs from packing
- epm repack.d/generic.sh: add correct defattr
- epm pack pantum: fix tar name handling (there are no spaces more)
- epm sf: skip missed contents_index files
- epm: export EPMVERSION for all tools

* Sat Apr 06 2024 Vitaly Lipatov <lav@altlinux.ru> 3.62.1-alt1
- epm play r7-office-organizer: force latest version due bug with package name
- epm-download: __download_pkg_urls(): add workaround for spaces in downloaded files
- eget: add list url support for .md (markdown)
- eget: always use filter for separated mask
- epm play: add cursor
- __add_to_contents_index_list: skip missed files
- epm whatdepends: separate ALT case
- epm assure: check if the package is installed before ask
- confirm_info: print out question message to /dev/stderr

* Thu Apr 04 2024 Vitaly Lipatov <lav@altlinux.ru> 3.62.0-alt1
- stable release
- epm play: add raindrop.io
- epm play rustdesk: skip nighttly downloading, rewrite repack
- epm info: stop Changelog list on ALT

* Thu Apr 04 2024 Vitaly Lipatov <lav@altlinux.ru> 3.61.5-alt1
- eget: select IPFS gateway if gateway mode is forced
- epm play: add obs-linuxbrowser
- epm play: Added flatpak support
- epm-mark: add aliases install/remove for manual/auto (dnf compatibility)
- epm update: run upgrade with used with args
- epm-repack: drop strict eepm version requires, drop rpm-build requires
- epm-sh-functions: enable gettext translation
- add initial po/Makefile

* Wed Apr 03 2024 Vitaly Lipatov <lav@altlinux.ru> 3.61.4-alt1
- epm-repack-rpm: check package name after spec fixing
- epm play yandex-messanger: rename package chats to yandex-messenger
- epm play r7-office-organizer*: fix removing on ALT (fix package name)
- epm play.d/common.sh: allow a few packages in PKGNAME (assume they with the same version)
- epm play: add i586-openssl098
- epm-programs: add --short support
- epm play telegram: add direct URL support
- epm play mailruagent: rewritten
- epm repack cascadeur: rewritten
- epm pack flashplayer: move all code from repack rule
- epm pack Telegram: move desktop/icons from repack rule
- epm pack 64Gram: move icons/desktop from repack rules
- epm repack cuda-z: move icons/desktop from repack rule
- epm repack vkteams: move icons/desktop from repack rule
- epm play: Added snap support

* Tue Apr 02 2024 Vitaly Lipatov <lav@altlinux.ru> 3.61.3-alt1
- epm play chrome: fix downloading
- epm play: add popcorn-time
- epm play: add tradingview
- epm play element-desktop: add direct URL
- epm play kyodialog: update to 9.3
- epm play: add support for run direct script
- epm play.d/common.sh: do fatal if there are a few packages in PKGNAME
- epm play onlyoffice: fix is_glibc_enough call

* Mon Apr 01 2024 Vitaly Lipatov <lav@altlinux.ru> 3.61.2-alt1
- epm play: fix forcing version with --ipfs
- epm play myoffice: add direct download for known version
- epm pack snap4arduino: use .tar as intermediate archive
- epm play librewolf: fix download for ALT 10
- distr_info: add initial support for OpenMandrivaLx
- epm play: rewrite r7-office-organizer, add r7-office-organizer-pro
- epm repack rudesktop: drop original requires

* Mon Apr 01 2024 Vitaly Lipatov <lav@altlinux.ru> 3.61.1-alt1
- epm release-upgrade: add rule for OpenMandrivaLX (untested)
- epm repack.d/common.sh: add tags Requires, Conflicts, Provides after main tags
- epm play: fix icons install for JetBrains products
- epm repack: add apache-netbeans rule to ignore some deps
- epm play anydesk: use direct link to workaround against buggy vendor server

* Mon Apr 01 2024 Vitaly Lipatov <lav@altlinux.ru> 3.61.0-alt1
- epm play angie: update distros
- epm play: add kyocera-sane
- epm repack ungoogled-chromium: fix duplication .desktop file
- epm repack 64gram: disable autoupdate
- epm pack/repack: download package in any case
- rsync_alt_contents_index: add warning if rsync check is failed
- epm play guardant: use repack for all rpm based distros
- epm pack sidequest: fix icons install
- epm play virtualhere: replace legacy converting code to epm pack using
- epm play snap4arduino: rewrite via epm pack
- epm play sublime: rewrite via epm pack
- epm play.d: introduce warn_version_is_not_supported() and use it
- epm play logseq: move repacking to pack.d
- epm play liteide: move repacking to pack.d
- epm play: add URL where missed
- epm play common: switch to update to latest known version
- epm play common.sh: use last unknown version if --ipfs in use
- epm play: replace epm tool eget with just eget
- epm play: add mytonwallet
- epm repack: add check if the package name is the same as was in play.d script
- epm pack.d/generic-appimage.sh: improve PRODUCT/VERSION separating
- epm play xod-ide: fix downloading and repacking
- epm repack.d/generic-appimage.sh: set PRODUCTCUR (as lowercased PRODUCT) and create link if they differs
- epm play: cleanup rudesktop download and repacking
- epm play.d: add override_pkgname and use it
- epm play telegram: fix beta support
- epm play: install latest tested version by default
- epm repack.d/generic.sh: fill only empty Summary
- eget: add support square brackets as wildcards
- epm-repack-rpm: run fix spec after repack scripts
- epm play pantum: full rewrite
- epm play epsonscan2: rewrite, split epsonscan2-non-free-plugin separately
- epm play epson-printer-utility: cleanup
- epm repack: add support for .appimage (low case) extension
- epm pack.d/generic-appimage.sh: don't override package version with X-AppImage-Version (can be wrong)
- epm play: fix version issues (installing by version package we get before)
- epm play.d/common.sh: implement install_pkgurl and install_pack_pkgurl and use it (repack rpm packages for any distro)
- epm play piktomir: clean up via pack.d/piktomir.sh
- epm play: remove obsoleted sputnik-browser, net.downloadhelper.coapp.sh
- epm play cnrdrvcups-ufr2: enable repack for rpm
- epm play aksusbd: update to 9.15, switch to IPFS
- epm pack.d/generic-appimage.sh: fix for version started with v
- epm play: add NotepadNext
- epm pack: add create_file() and use it
- epm repack: huge cleanup
- epm repack: remove unused scripts

* Thu Mar 28 2024 Vitaly Lipatov <lav@altlinux.ru> 3.60.13-alt1
- epm play: add mailspring
- epm-remove: stop hi level removing when --noscripts is used
- epm play telegram: add check for glibc 2.28
- epm play: add sidequest
- epm play: add element-desktop
- epm play: add mattermost-desktop
- epm-assure: keep installed packages
- epm-autoremove: stop on AstraLinux (unsupported by the distro)
- epm: allow scripts in Kaspersky packages
- epm repack PacketTracker: improved for 8.2 and 8.2.1
- epm play packet-tracer: add install from sysnettechsolutions
- epm play: add epson-printer-utility
- epm-repack-rpm: use fakeroot when is not root (to avoid alien warning about root)
- vdhcoapp: fix package name
- eget: hide missed Brave's ipfs error
- eget: add support for a new IPFS gateways
- epm play: add nwjs-ffmpeg-prebuilt
- epm repack trueconf: fix for trueconf client since 8.4.0.1957

* Tue Mar 26 2024 Vitaly Lipatov <lav@altlinux.ru> 3.60.12-alt1
- eget: fix --check using (also allow --check for backward compatibility)
- epm play: add yandex-messenger
- epm play: add pfusp (Ricoh SP-1120N / SP-1125N / SP-1130N Image Scanner Driver)
- epm play: add webots

* Sun Mar 24 2024 Vitaly Lipatov <lav@altlinux.ru> 3.60.11-alt1
- repack.d: remove scripts with only add_libs_requires (it is default behaviour)
- epm play: add xnconvert
- epm-pack: change HOME to $(pwd) for pack.d scripts
- epm play brave: drop dev build
- epm play: add reaper
- epm pack.d/generic-appimage.sh: add workaround for empty version in the desktop file
- epm play yuzu: switch to IPFS archive
- epm play virtualhere: fix version retrieving
- epm repack net.downloadhelper.coapp.noffmpeg: add conflict to net.downloadhelper.coapp
- epm play todoist: cleanup for new AppImage naming scheme
- epm pack generic-snap.sh: fix icon placement and desktop file
- epm play geogebra: restore install via IPFS store
- epm play freeplane: fix download URL
- epm repack ipera-mediaserver: fix requires
- epm play t1client: update download URL
- epm pack far2l-portable: fix package name as far2l-portable
- epm play yandex-music: fix package name
- epm-full_upgrade: don't stop if epm play is failed
- epm pack: add davinchi-resolve
- epm pack: add postman
- add epm Downgrade (update and downgrade)
- epm play lunacy: don't install if glibc is too old
- epm repack postman: packing as electron app
- epm play: add unsupported docker-desktop
- eget: replace --check with --check-url and --check-site

* Sun Mar 17 2024 Vitaly Lipatov <lav@altlinux.ru> 3.60.10-alt1
- distr_info: identify all Fedora based system as Fedora
- epm-addrepo: fixes for URLs to ALT repos
- epm pack vkteams: fix unpacking
- epm play: add wing (ALT bug 47465)
- epm play teamviewer: add aarch64
- epm play: print package description before install
- epm play: add ridoclnx
- epm repack r7-office: add comment
- epm play: onlyoffice.sh: use --repack for all platforms
- epm repack: update onlyoffice-desktopeditors
- epm repack: add support for --verbose and --nodeps

* Mon Mar 11 2024 Vitaly Lipatov <lav@altlinux.ru> 3.60.9-alt1
- epm repack.d/common.sh: skip alt specific on non ALT systems
- epm pack.d/generic-appimage.sh: get VERSION from X-AppImage-Version field of a desktop file
- epm repack: run add_libs_requires by default
- epm play viber: use AppImage
- epm play: add tonkeeper
- epm repack: add net.downloadhelper.coapp.noffmpeg
- epm play r7-office: update for support new versions
- add_chromium_deps(): remove libatopology.so.2
- epm repack balena-etcher: move to /opt
- epm repack: add hack for get AppImage version from URL
- epm play: add neovide
- epm repack librewolf: fix repacking

* Mon Mar 11 2024 Vitaly Lipatov <lav@altlinux.ru> 3.60.8-alt1
- epm-sh-altlinux-contents-index: fix update content index
- epm repack plex-desktop: fix repack with eepm-rpm-build
- epm-search: don't use -- in dnf/yum search
- set_sudo: check sudo twice
- distr_info: use lastest ID_LIKE word
- distr_info: fix Android version detection
- epm play yandexmusic: update download package name
- repack.d/generic.sh: disable /usr/lib/.build-id generating
- epm repack google-chrome-stable: fix summary, add conflicts to google-chrome-preinstall
- repack.d/unigine-superposition.sh: stop require libQt5Test.so.5
- epm play: rename yandexmusic.sh to yandex-music.sh
- epm play: don't check if a play script is executable
- epm repack teamspeak3: add libwebp6 install (fix github issue 64)
- epm repack teamspeak3: remove unusable libqwayland*
- epm play teamspeak: update versions
- epm play: add singularityapp (fix github issue 49)
- epm requires: check every file separately
- epm repack singularityapp: remove common libs
- epm play: add vk-messenger (fix github issue 50)

* Tue Feb 20 2024 Vitaly Lipatov <lav@altlinux.ru> 3.60.7-alt1
- epm-update: skip apt-cache (use too much time)
- /etc/pkgallowscripts.list: allow scripts for eepm as a hack
- epmp switch-to-nvidia.sh: added check kflavour
- epm-repofix: rewrite epm repo change
- epm prescription i586-fix: no remove in auto mode
- epm repack anydesk: add missed gtk gl libs
- epm play switch-to-nvidia.sh: add --force support
- epm play switch-to-nvidia: cleanup check_run_kernel
- epm repack sbb: fix libcurl-gnutls.so.4(64bit) require (ALT bug 47890)

* Thu Feb 08 2024 Vitaly Lipatov <lav@altlinux.ru> 3.60.6-alt1
- epm repack net.downloadhelper.coapp: add json for browsers
- add ALT_BRANCH_ID support for ALT SP Workstation
- repack.d/net.downloadhelper.coapp.sh: fix path
- epm play rstudio: add ROSA support
- epm-repack-rpm: try use hard link during copying
- epm-sh-functions: fix BIGTMPDIR
- epm repack librewolf: fix dependencies
- epm-epm_install: use SYSTEMARCH for distro independent arch checking
- epm-repolist: add support for apt-dpkg
- epm play wine: add support for wow64 build
- epm prescription switch-to-nvidia: fixed check kernel version and added make-initrd
- epm play: add upscayl (thx @bbadon)
- epm play: add yandexmusic

* Sat Dec 23 2023 Vitaly Lipatov <lav@altlinux.ru> 3.60.5-alt1
- epm repack Telegram: disable updater
- epm play telegram: set maximal version for glibc
- epm play viber: use only latest Viber version
- epm play vdhcoapp: add support for 2.x version

* Tue Nov 21 2023 Vitaly Lipatov <lav@altlinux.ru> 3.60.4-alt1
- epm play vivaldi: disable install external codecs
- epm-sh-functions: allow override error comment with EPMPROMOMESSAGE
- epm pack k3s: add symlinks
- epm-install: fix broken grep rule
- epm prescription switch-no-nvidia: add ROSA support via kroko-cli
- epm prescription switch-no-pipeware: add ROSA support
- epm repo change: add support for ftp.altlinux.org and mirror.eterfund.org
- __epm_assure_7zip: install 7-zip firstly
- epm pack: fix dir permissions for AppImage
- update switch-to-nvidia.sh. More packages. Add vesa as cleanup xorg trigger (#45)
- update switch-to-nvidia.sh (#46)
- epm repack Telegram: revert desktop name to origin
- epm addrepo: add deferred repo support
- update switch-to-nvidia.sh (#47)
- epm play librewolf: repack for alt
- epm repack: add workaround for missed icons
- epm play: add xod-ide support
- epm-update: update local packages list only if /etc/bash_completion.d is exists

* Fri Sep 22 2023 Vitaly Lipatov <lav@altlinux.ru> 3.60.3-alt1
- epm repack: add support for plk-sane
- epm play: add webcord
- epm play pantum: replaced set_autoreq by add_libs_requires
- epm play powershell: fix get version from github
- epm play rememberthemilk: hidden from the list
- epm play duplicati: replaced set_autoreq by add_libs_requires
- epm play kyodialog: replaced set_autoreq by add_libs_requires
- epm play firefox-nigtly: replaced set_autoreq by add_libs_requires
- epm play duckstation: move to preview version
- epm play t1client: added ignore_lib_requires libmng.so.1
- epm play far2l-portable: move to AppImage

* Fri Sep 22 2023 Vitaly Lipatov <lav@altlinux.ru> 3.60.2-alt1
- epm play steam: fix bug
- epm play common.sh: allow removing for packages from the distro repo
- epm repack generic.sh: override version with value from eepm.yaml file
- epm play: add guardant (glds)
- epm repack atom: fix packing with eepm-rpm-build
- epm prescription switch-to-nvidia: added nvidia-modprobe (for the nvenc codec to work)
- epm repack wps-office: fix broken deps
- epm-sh-functions: fix BIGTMPDIR
- epm play zoom: fix broken deps
- epm play common.sh: accelerated find provides, fix objdump a.out, skipping empty lines in function add_libs_requires
- epm play spotify: fix broken deps
- epm play sane-panakvs: replaced set_autoreq by add_libs_requires
- epm play realvnc-viewer: replaced set_autoreq by add_libs_requires
- epm play realvnc-server: replaced set_autoreq by add_libs_requires
- epm play pycharm-professional: replaced set_autoreq by add_libs_requires
- epm play jetbrains-toolbox: replaced set_autoreq by add_libs_requires
- epm play: add SKIPREPACK for packages allowed install nonmodified
- epm repack: add printer-driver-pantum.sh
- epm play angie: fix repo for ALT and Astra
- erc: fixed 7z working with spaces in names
- erc: added assume Yes on all queries for unpack with 7z

* Sat Aug 26 2023 Vitaly Lipatov <lav@altlinux.ru> 3.60.1-alt1
- epm repack common.sh: speedup requires retrieving
- epm repack-rpm: try install eepm-rpm-build
- epm repack: use cpio fixing only for rpm/deb
- epm repack: fix chat-gpt repack issue

* Thu Aug 24 2023 Vitaly Lipatov <lav@altlinux.ru> 3.60.0-alt1
- epm play: add teamspeak3, teamspeak5, chatgpg-desktop, idea-community
- epm play: add rememberthemilk, rupost, powershell, dbeaver
- epm play: add thinlic-client, balena-etcher, bitwig-studio
- epm play angie: update supported distros
- epm: fix args for epm tool
- epm play: add 1c-connect
- epm-check_updated_repo: add support for LISTS from apt-config (see ALT bug 46987)
- epm repack yandex-browser: set update-ffmpeg as non executable
- epm repack generic.sh: do fix_cpio_bug_links (workaround for ALT bug 42189)
- epm repack teamviewer: rewrite
- epm repack: telegram: fix .desktop filename to work correctly in Wayland
- epm prescription: add glusterfs10, glusterfs11
- epm-downgrade: restore suddenly removed code for full downgrade (ALT bug 47048)
- epm repack bitwarden: use electron deps
- epm repack: rewrite with UNIREQUIRES and predefined lists
- epm repack: add missed yandex-browser-corporate-codecs-ffmpeg-extra.sh
- epm play steam: install only from repo on ALT
- use LC_ALL=C instead of LANG=C
- epm-repack-rpm: use eepm-rpmbuild if available
- epm play trueconf: fix package name
- epm play: add trueconf-server
- epm repack *codecs-ffmpeg: disable autoreq, cleanup
- epm restore: add pyproject.toml support
- epm play: check available glibc, not distro version
- epm play common: add is_openssl_enough, is_pkg_enough, is_glibc_enough
- epm repack: add is_soname_present and use it for chat-gpt
- epm play rudesktop: repack for ALT
- ercat: add --quiet support
- epm repo add: fix quoting, add --force support
- epm play wine: don't install wine-mono, wine-gecko directly
- epm repack kyodialog: fix version
- epm-install-alt: fix install kernel modules
- epm play: drop support for options without --
- epm repack: stop autoreq: yes for some scripts
- epm repack generic-appimage: use add_libs_requires
- epm repack: skip ALT only macros using when epm-rpm-build is used
- epm play: use ffmpeg-plugin-browser on ALT
- epm repack: skip /usr/lib and /usr/lib64 dir
- epm play rustdesk: allow install latest 1.2.2 version and fix 1.1.9 install
- fix breaking typo in i586-support.sh
- epm repack cnrdrvcups-ufr2-uk: fix issue with fixed libjbig

* Sat Jul 22 2023 Vitaly Lipatov <lav@altlinux.ru> 3.59.0-alt1
- epm play: add rpcs3, pcsx2, duckstation
- epm play signal: switch to new way to get the latest version
- epm play: add clion, idea, phpstorm, webstorm
- epm play: speed up apps list
- epm play opera: fix install on deb systems
- epm play yandex-browser: fix install corporate on rpm systems

* Fri Jul 21 2023 Vitaly Lipatov <lav@altlinux.ru> 3.58.4-alt1
- epm play: add pachca
- epm assure: don't print to stdout ever in --verbose
- epm pack hplip-plugin: add --nox11 (ALT bug 46507)
- epm repack: rewrite skype repacking (ALT bug 45502)
- epm play vkteams: implement via epm pack
- epm list: implement --upgradable
- epm play yandex-browser: install for ALT from rpm, add support for corporate package

* Fri Jul 21 2023 Vitaly Lipatov <lav@altlinux.ru> 3.58.3-alt1
- epm update --content-index: ignore errors
- epm update: refactoring
- epm play add yuzu support
- epm play add pgadmin4
- epm play bitrix24: repack always, improve repacking

* Wed Jul 19 2023 Vitaly Lipatov <lav@altlinux.ru> 3.58.2-alt1
- epm play teams: restore install, via web.archive.org
- epm play: add bitrix24
- epm play: add figma
- epm prescription switch-to-nvidia: update kernel only instead of full-upgrade, do i586-fix after all
- epm-repack-rpm: improve icon subdirs removing from packing
- distr_info: detect apt-get firstly
- epm repack: set umask 022 before repack

* Tue Jul 18 2023 Vitaly Lipatov <lav@altlinux.ru> 3.58.1-alt1
- epm repack cnrdrvcups-ufr2-uk: use UNIREQUIRES
- epm repack yandex-browser: fix Provides (ALT bug 46967)
- epm repack Telegram/64Gram: add deps from ldd output for the main binary
- epm repack code/codium/draw.io: use add_electron_deps
- epm requires: add ELF support
- distr_info: don't print orig version if it is the same as release
- epm prescription: update switch-to-nvidia
- epm repoindex: drop sudo
- distr_info: get_service_manager: use 1 process name by default

* Sat Jul 15 2023 Vitaly Lipatov <lav@altlinux.ru> 3.58.0-alt1
- distr_info: get_service_manager: check if systemd is running with pid 1
- epm play common.sh: use is_repacked for --installed
- epm repack ipera-client: add missed require (ALT bug 43761)
- epm-repack-rpm: call generic-default if there is no special repack script
- epm repack: use AutoReq: no, AutoProv: no by default
- epm-download: force download for repack
- epm mark showhold: add --short support for dnf
- epm mark: add checkhold
- epm mark: dnf: skip checking if versionlock is not installed
- distr_info: user HOME_URL if BUG_REPORT_URL is empty
- distr_info: use VENDOR_ID for select pkgtype
- epm repack: fix cnrdrvcups-ufr2-uk
- epm provides: add --short support for apt, separate requires by lines
- epm print compare version: implement via lua:print for non ALT rpm)
- epm repack common: implement add_unirequires and UNIREQUIRES support
- epm repack common: chmod 0755 all executable targets
- epm repack cuda-z: use UNIREQUIRES
- epm repack zoom: switch to UNIREQUIRES
- epm repack anydesk: switch to UNIREQUIRES
- epm repack: switch to add_electron_deps and add_chromium_deps
- epm play anydesk: fix download latest version

* Fri Jul 14 2023 Vitaly Lipatov <lav@altlinux.ru> 3.57.14-alt1
- epm play: rewrite packages list operation via join
- erc: don't expand symlink in a path to a archive
- erc: extract_archive(): add tgz unpacking
- epm repack wps-office: fix segfault (ALT bug 45683)
- epm play onlyoffice: all get any version from github releases
- epm play onlyoffice: use 7.3.3 for p9 and c9f2
- epm play: add t1client support
- epm pack kubo: install /usr/bin/ipfs as executable

* Wed Jul 12 2023 Vitaly Lipatov <lav@altlinux.ru> 3.57.13-alt1
- epm play: add portmaster
- epm play todoist: fix package name
- epm play ungoogled-chromium: keep old version due libc.so.6(GLIBC_2.33)
- epm play: remove repack for rudesktop
- epm pack: fix binary permissions for 64Gram/Telegram (7z issue)
- epm repack generic-appimage: fix EXEC getting from desktop file
- epm: add notify about --no-check-cerificate

* Mon Jul 03 2023 Vitaly Lipatov <lav@altlinux.ru> 3.57.12-alt1
- epm play: add unifiedremote
- epm sf: fix index update
- epm play libicu56: use http (ALT bug 46508)
- epm play vinteo.desktop: fix url (ALT bug 46501)
- epm repack synology-drive: fix libnautilus issue (ALT bug 46509)
- epm repack generic-appimage: get PRODUCTCUR from desktop file
- epm play mssql-tools: fix download url
- epm repack brave: disable AutoReq
- epm prescription i586-support: fix typo
- epm prescription i586-fix: check vulkan-amdgpu only on ALT p10
- erc: add support for repack tgz->tar in 7z mode
- erc: use tar for tar creating
- distr_info: treat 0.x version as Sisyphus

* Sun Jul 02 2023 Vitaly Lipatov <lav@altlinux.ru> 3.57.10-alt1
- epm play: add eXpress client
- epm play: add firefox-nightly
- epm play: add weasis
- eget: fix concatenate_url_and_filename()

* Thu Jun 29 2023 Vitaly Lipatov <lav@altlinux.ru> 3.57.9-alt1
- epm play: add hansoft-client
- epm prescription i586-fix: fix missed support
- epm print info: add epm version output
- epm check_updated_repo: apt based only

* Tue Jun 27 2023 Vitaly Lipatov <lav@altlinux.ru> 3.57.8-alt1
- epm list --available: fix for yum
- epm play steam: don't use deb if package can be installed from the repo
- epm play netbeans: fix install latest version (ALT bug 46505)
- epm play netbeans: change download url to support any released version, not latest only
- epm: fix description for epm sf
- epm repack anydesk: add all needed packages to requires
- generic-appimage: fix file permissions
- eepm.spec: drop update-kernel, apt-scripts from requires

* Wed Jun 07 2023 Vitaly Lipatov <lav@altlinux.ru> 3.57.7-alt1
- epm repack: add_requires: for ALT only
- epm repack audiorelay: disable AutoReq, add manual requires
- epm repack k3s.sh: fix unitdir (for systemd services)
- epm repack anydesk: fix requires
- epm play commfort-client: get version from the site
- epm-filelist: add missed module epm-check_updated_repo
- epm play i586-fix: call i586-support firstly
- epm play aksusbd: add support for i386, aarch64, armhf
- distr_info: export SYSTEMARCH (-a)
- epm play: fix (arch dependent) list for deb systems
- distr_info: don't export vars, set only
- epm-sh-functions: don't export DISTRVENDOR

* Mon May 29 2023 Vitaly Lipatov <lav@altlinux.ru> 3.57.6-alt1
- epm repo index: add x86_64-i586 support
- prescription: just add pipewire script
- epm clean: add --direct support and print about a possibility to use it
- epm check_updated_repo: add check if apt indexes is never updated
- don't handle ALTServer distro separately
- distr_info: fix ID_LIKE support, update tests

* Sun May 28 2023 Vitaly Lipatov <lav@altlinux.ru> 3.57.5-alt1
- distr_info: add ID_LIKE support and small fixes
- fix content info checking

* Sat May 27 2023 Vitaly Lipatov <lav@altlinux.ru> 3.57.4-alt1
- epm repopkg: always use i586 arch for 32 bit packages
- epm-sh-functions: hide missed TMPDIR warning
- epm provides: improve for dnf
- epm play logseq: fix name
- epm: check if /dev/stdin is pipe when check command in stdin

* Tue May 23 2023 Vitaly Lipatov <lav@altlinux.ru> 3.57.3-alt1
- added --nox11 to pack.d/far2l-portable.sh (ALT bug 45869)
- epm repack ungoogled-chromium: fix chrome-sandbox name
- epm repack discord: disable autoreq, add fixed reqs
- epm play flyview-server: add comments about user, create var dir (ALT bug 45630)

* Tue May 23 2023 Vitaly Lipatov <lav@altlinux.ru> 3.57.2-alt1
- i586-fix: added libd3d
- epm repack.d/generic.sh: improve python3 support
- simplify download via eget, parse result strictly
- epm full-upgrade: add --interactive support (ask for every step)
- esu: add messages if sudo or su is missed or not accessible
- epm addrepo: install apt-https if add https:// repo
- epm play: use https only
- epm play: add logseq support
- epm play: add freeplane
- epm requires/provides: add support for remote files (url)
- epm repack: ungoogled-chromium: fix chrome-sandbox name
- epm repack epsonscan2: fix linking
- epm repack 64Gram: fix updater disabling
- epm play cascadeur: revert to 2022.3.1 version
- epm filelist/search-file: move content index update to epm update

* Mon May 15 2023 Vitaly Lipatov <lav@altlinux.ru> 3.57.1-alt1
- epm-sh-functions: add more diag info about tmp, drop rmdir for removed tmp files
- revert "disable bash completion for epm (see alt bug 46146)"
- epm repack: restore fixing tarball files permissions
- epm repack mobirise: add libjpeg8 require for newest versions

* Mon May 15 2023 Vitaly Lipatov <lav@altlinux.ru> 3.57.0-alt1
- disable bash completion for epm (see alt bug 46146)
- epm play: add piktomir
- epm play: add epsonscan2
- epm repack gitkraken: disable perl requires (todo: remove embedded git?)
- epm-install: improve interactive mode
- epm download: check file after eget
- epm ei: check stable branch for eepm install only, trying install eepm from the repo
- epm ei: improve checking for url(s) returned from Korinf repo
- epm pack: rewrite and fix --repack logic

* Sun May 14 2023 Vitaly Lipatov <lav@altlinux.ru> 3.56.1-alt1
- eget: add --get-ipfs-cid to help, fix for case when IPFS is disabled (no accessible gateway)
- epm repack: fix hack for empty Summary
- epm pack.d/generic-snap.sh: fixes
- epm play: add plex-desktop
- epm pack.d: fix generic-appimage.sh
- epm download: use BIGTMPDIR for temp download dir

* Sun May 14 2023 Vitaly Lipatov <lav@altlinux.ru> 3.56.0-alt1
- epm repack hplip-plugin: add hplip require
- epm full-upgrade: fix --assumeyes option for flatpak
- epm play: use short epm version for get ipfs db
- epm policy: implement via dnf/yum info for dnf/yum based systems
- epm forbids * in any package names
- epm: add epm grep as alias for epm qp
- epm: modify PATH only for subprocess
- epm pack 1c83client: use esu instead of SUDO
- epm: introduce --debug and use it to enable bash -x
- improve load_helper to skip repeated include
- epm repack: use epm_status_repacked() instead if checking inplace
- epm pack: refactoring, move script runnning to a separate func
- epm: implement --put-to-repo=/path/repo support
- add epm tool yaml
- epm: fix --norepack option
- epm pack.d: add generic-snap.sh
- epm repack: implement all pack related things via pack code
- epm repack: set Distribution: EEPM, fix epm status

* Fri May 12 2023 Vitaly Lipatov <lav@altlinux.ru> 3.55.8-alt1
- epm play: add k3s
- epm play: add webdavmailrucloud
- epm autoorphans: implement skip packages on hold
- epm-sh-install: skip vendor/scripts warning in dryrun mode
- epm full-upgrade: implement --dry-run (--just-print) support
- add initial epm bash completion
- epm download __download_pkg_urls(): allow download any files
- epm full-upgrade: add --no-clean (via config too) to disable clean after upgrade
- epm play --list-installed-packages: print packages for hidden apps too
- epm repack discord: rewrite files install part
- epm repo reset: implement for ALT
- epm repo save/restore: add to help, change work dir
- epm repo status: implement for apt
- epm assure: move warning text from assure_exists()
- assure_exists(): make interactive by default, mark as auto installed (ALT bug 42240)
- epm repack jetbrains-toolbox: rewrite install script (ALT bug 45870)

* Mon May 08 2023 Vitaly Lipatov <lav@altlinux.ru> 3.55.7-alt1
- epm install kernel-module*: skip install if there is no any kernel
- epm play virtualbox-extpack: rewrite to use package install
- epm repack generic.sh: disable rpmlint
- epm play: add hplip-plugin
- epm update: save all available packages after update

* Mon May 08 2023 Vitaly Lipatov <lav@altlinux.ru> 3.55.6-alt1
- epm play: add flashplayer
- epm play: add audiorelay
- epm play: add virtualbox-extpack
- esu: add support for quoted args (with spaces)
- epm play: use esu instead of $SUDO
- epm play common.sh: check for package status before remove
- epm downgrade: download files by pkg_urls in a common place
- epm downgrade: run downgrade only for installed packages

* Sun May 07 2023 Vitaly Lipatov <lav@altlinux.ru> 3.55.5-alt1
- makefile: set path in esu too
- epm-sh-functions: set_sudo(): improve messages
- epm play: add virtualbox
- epm install: satisfied with any installed requested package
- epm install: implement correct install kernel module support
- epm-repo-addkey: hide extra requires (gnupg)

* Fri May 05 2023 Vitaly Lipatov <lav@altlinux.ru> 3.55.4-alt1
- epm play add gitkraken
- epm play: rename r7office to r7-office
- epm play: add r7-office-organizer
- epm status: add --certified support (for packages we trust)
- epm repack: fix some requires
- pack missed esu

* Fri May 05 2023 Vitaly Lipatov <lav@altlinux.ru> 3.55.3-alt1
- eget: fix github json handling (some servers return optimized nonformatted answer)
- epm install: add missed --simulate support for hilevel command
- epm i586-fix: add only installable ngvidia_glx i586 packages
- epm play i586-fix: use --no-remove for install
- epm repack: use --no-remove for install
- epm repack: use PREINSTALL_PACKAGES install way
- eget: use correct http download backend for ipfs via gateway
- epm play: add commfort-client (wine)
- epm-upgrade: for url download files to upgrade
- add esu command (sudo -l / su - wrapper)

* Wed May 03 2023 Vitaly Lipatov <lav@altlinux.ru> 3.55.2-alt1
- epm install: move alt, apt-dpkg, rpm install to separate files
- epm play: add joplin, novelwriter
- epm install: use --skip-installed when install requires for rpm package with --noscripts
- epm play brave: fix short name issue
- epm repack rpm: drop icons dirs from packing
- epm play yaradio-yamusic: fix icon packing
- epm repo addkey: allow missed url with gpg key
- epm repo add: add autoports supports
- epm repack unigine-superposition: fix icons packing
- epm repack common.sh remove_dir(): more correct removing
- epm repack net.downloadhelper.coapp: fix mozilla dir
- epm repack net.downloadhelper.coapp: use ffmpeg and xdg-open for the system

* Mon May 01 2023 Vitaly Lipatov <lav@altlinux.ru> 3.55.1-alt1
- epm play: fix bitwarden, wpsoffice, trueconf
- epm: add Requires: update-kernel for ALT
- distr_info: allow override distr via DISTRNAMEOVERRIDE or latest arg
- epm play: rewrite IPFS DB download, check epm specific version URL
- epm play common.sh: update to latest available version in any case
- epm repack trueconf: use requires from the original package
- epm repack trueconf-server: improve preinstall packages
- epm repack: drop old libicu in requires
- eget: add support for UTF-8 filename in Content-disposition
- epm: change CMDSHELL to /usr/bin/env bash and use CMDSHELL for call scripts

* Sun Apr 30 2023 Vitaly Lipatov <lav@altlinux.ru> 3.55.0-alt1
- epm play brave: fix download
- epm play anydesk: fix version
- epm play: add bitwarden
- epm play: add unityhub
- epm repo addkey: fix download key
- epm pack 1c83-client: fix unpacking, use erc
- epm play: add --remove all support
- eget: fix for brave go-ipfs
- epm repo addkey: allow key name as first arg
- epm status: add --installable
- epm play angie: use new order for epm repo addkey
- epm play: enable whatsapp support for other distro
- epm repack vk-calls: add /etc/tmpfiles.d/vk-calls.conf
- emp-sh-functions: set TMPDIR if missed
- epm repack: run repack scripts with buildroot dir as current dir
- epm: add unknown options to pkg_options
- epm: improve args separating
- for extra repos use eget, not rsync
- rewrite tmp file cleaning
- distr_info: resort functions
- optimization: use eval distr_info --print-eepm-env instead of separated calls
- use /usr/bin/env bash shebang

* Thu Apr 27 2023 Vitaly Lipatov <lav@altlinux.ru> 3.54.0-alt1
- epm play: fix synology-chat
- epm play: add youtube-music
- epm play: add angie support
- epm play/pack: add install some Pantum drivers
- epm play brave: rewrite
- epm pack: improve working with tmpdir, simplify
- epm fatal/warning: colorify only key word
- epm repo add: add Alpine support
- epm repo addkey: add Alpine support
- epm repo addkey: add dnf/yum support
- epm repo addkey: improve ALT support
- epm pack.d/common.sh: add exit to return_tar()
- epm play: fix version as second arg
- epm play wine: fix install with --only-i586
- epm upgrade: pass -V when --verbose (for apt based systems)
- epm install: improve --noscripts workaround
- epm-sh-functions erc(): install p7zip in any case

* Wed Apr 26 2023 Vitaly Lipatov <lav@altlinux.ru> 3.53.1-alt1
- epm play: add yaradio-yamusic
- epm play: add lycheeslicer support
- epm: use bash directly
- serv: add all initial detection, use bash directly
- epm play: add libicu56 (for ALT only)
- epm repack trueconf: update script
- epm play.d/common.sh: fix PKGNAME detection
- epm repack synology-drive: ignore if removed extra files is missed
- epm play: fix download name in various scripts
- epm play: update synology* scripts
- eepm.spec: drop BR: rpm-build-intro (isn't used anymore)

* Tue Apr 25 2023 Vitaly Lipatov <lav@altlinux.ru> 3.53.0-alt1
- epm repack microsoft-edge: use one file, add conflicts
- epm play: update IPFS DB every time (and merge with sort)
- epm status: add --validate (check for package correctness)
- epm play: add check for origin of install repo for all targets
- epm play: fix --force handling
- fatal(): add epm version to error message
- epm status --original: don't check Signature field
- epm autoorphans: don't call epm remove without packages
- pkgallowscripts.list: add lsb-cprocsp exclude
- i586-fix.sh: comment out NetworkManager-libnm
- make epm update-kernel no fatal on apt systems
- epm play: rewrite to support set version where possible
- rewrite check for package vendor and package source
- rename --thirdpart to --thirdparty

* Mon Apr 24 2023 Vitaly Lipatov <lav@altlinux.ru> 3.52.7-alt1
- makefile: drop bashisms
- epm restore: add meson.build support
- epm-sh-functions: set_sudo: improve sudo checking
- epm play zerotier-one: get latest version from the site
- implement epm status [--installed|--original|--thirdpart|--repacked]
- epm repack: save repacked packages with epm release
- epm-sh-functions: __epm_check_if_package_from_repo(): add check for empty Signature field
- epm play: check already installed package with is_repacked_package (implemented via epm status)
- epm play: add pencil support

* Sun Apr 23 2023 Vitaly Lipatov <lav@altlinux.ru> 3.52.6-alt1
- makefile: fix install play.d

* Sat Apr 22 2023 Vitaly Lipatov <lav@altlinux.ru> 3.52.5-alt1
- tools_json: replace egrep with grep -E
- eget: add -H (--header) support
- epm play icq: get latest version from snapcraft.io
- distr_info: fix Manjaro support
- epm ei: use --auto in pipe mode
- generic-appimage.sh: use cd & run (some progs runs only relative to current dir)
- epm play: add clibgrab
- eepm.spec: move install code to Makefile
- eepm.spec: update Source URL
- remove yum subpackage (will pack separately)

* Sat Apr 22 2023 Vitaly Lipatov <lav@altlinux.ru> 3.52.4-alt1
- epm play: add cnrdrvcups-ufr2 support
- epm repo add/remove: add korinf support
- erc-sh-archive: add diag message if backend is missed
- erc-sh-archive: add checking for 7zr and 7zz
- epm-sh-functions erc(): check if some erc backend is installed and install p7zip if missed
- epm-repack: add p7zip require
- allow EPM_BACKEND and SERV_BACKEND to force backend to use
- epm-release_upgrade: remove apt-conf-sisyphus only if installed

* Fri Apr 21 2023 Vitaly Lipatov <lav@altlinux.ru> 3.52.3-alt1
- epm repack aksusbd: create empty /etc/hasplm/nethasp.ini (ALT bug 44480)
- epm play: net.downloadhelper.coapp
- epm print: fix: check if file is real package
- epm update: check for new Korinf version not with eepm from stable ALT branches
- epm ei: do nothing on stable ALT branches

* Thu Apr 20 2023 Vitaly Lipatov <lav@altlinux.ru> 3.52.2-alt1
- epm play: add lithium support
- epm play: add aksusbd
- epm play cascadeur: get build-id and version from the site
- epm repack: install packages only on ALT
- epm repack softmaker-freeoffice-2021: fix
- epm install: ignore /home dir as possible bin dir
- eget: restore missed quotes after href

* Wed Apr 19 2023 Vitaly Lipatov <lav@altlinux.ru> 3.52.1-alt1
- distr_info: print empty package type if unknown
- distr_info: add NixOS support
- epm repack kubo: fix conflicts
- epm play codium: check if the package is already installed from repo
- epm play chromium-gost and yandex-browser: fix checking for the package from repo
- epm: add some nix support
- epm pack: add support for version as third arg
- epm play: add initial support for cascadeur

* Mon Apr 17 2023 Vitaly Lipatov <lav@altlinux.ru> 3.52.0-alt1
- epm-sh_functions: add colors to fatal() and warning()
- epm install: add warning when install third-party software
- rename chocolatey -> choco
- eget: improve globbing symbol translation
- epm play: add kubo support
- epm install: redirect install by path (/usr/bin/git) to install via hi-level commands for all distro
- epm play: add sane-panakvs (Panasonic Scanner Driver for Linux)
- epm play: add print out for all epm commands
- epm play okular-csp: some improvements
- epm print contructname: improve delimiter issue
- epm play: fix URLs with fixed eget wildcards
- eget: disable checking for magic CID if IPFS is used
- eget: check Brave IPFS after local ipfs in IPFS auto mode

* Sat Apr 15 2023 Vitaly Lipatov <lav@altlinux.ru> 3.51.2-alt1
- epm play: add zerotier-one
- epm: fix warmup issue again
- epm: fix query-package, query (fix epm_package param using)

* Sat Apr 15 2023 Vitaly Lipatov <lav@altlinux.ru> 3.51.1-alt1
- epm play: fix shift when --ipfs
- eget: don't return put error in gateway mode

* Sat Apr 15 2023 Vitaly Lipatov <lav@altlinux.ru> 3.51.0-alt1
- distr_info: add missed fields for old ALT distro
- epm repack: add support for remotedesktopmanager
- epm repack.d/generic-appimage.sh: use correct icon name
- epm repack.d/generic-appimage.sh: add alternative link too
- epm repack.d/generic-appimage.sh: install /usr/share/icons/hicolor... if exists
- epm repack.d/common-chromium-browser.sh: add add_deps()
- epm repack.d/generic-appimage.sh: add predefined deps for electron based apps
- epm play: add todoist support
- epm repack.d/common-chromium-browser.sh: install/add deps only on ALT
- eget: fix get real url again
- epm-autoremove: force mark sudo as manual (some bug in a distro?)
- epm prescription i586-fix.sh: add libnm (needed for Steam)
- add support for termux-pkg
- epm search: use direct args
- epm: implement list-available
- epm packages: use direct args
- drop epm list, epm -l aliases for epm packages
- epm: implement list (with --available and --installed options)
- epm: improve winget support
- epm play: refactoring
- epm: add --disable-interactivity alias for --non-interactive
- epm ei: add special case for eepm install
- eget: fix embedded mode

* Wed Apr 12 2023 Vitaly Lipatov <lav@altlinux.ru> 3.50.1-alt1
- eget: fix --check
- eget: add filename support in ipfs://Qm...filename=real.name
- epm play unigine: fix name producing, fix url
- eget: hide IPFS mode status when IPFS mode is disabled
- eget: fix quiet mode, add --quiet alias for -q

* Wed Apr 12 2023 Vitaly Lipatov <lav@altlinux.ru> 3.50.0-alt1
- epm tool: add which command
- play/repack/pack common.sh: use epm tool which for is_command
- ungoogled-chromium: fix sandbox
- epm play: add --ipfs support
- epm install: fix --replacepkgs again
- epm repack: fix warning when we have repacking rule
- epm ei: fix checking for interactive mode
- epm repack vinteo.desktop: fix repacking on ALT/p9
- epm-update: fix checking for new eepm package
- epm play --ipfs: initialize db with site prepared data
- distr_info: don't use GNU sed extension
- epm: add EPMMODE: package, single, pipe, git
- epm repack: use EPM <support@eepm.ru> packager and skip warning if a package packaged by one
- epm play unigine*: skip temp dir
- epm: improve AlpineLinux support
- epm: add stats command
- epm play okular: improve message about CryptoPro
- eget: big rewrite to support IPFS mode (EGET_IPFS=disabled,auto,brave,local,gateway)
- eget: add EGET_IPFS_DB file support (save after download, get when download)
- eget: add --get-filename, --get-real-url, --get-response, --get-ipfs-cid
- eget: use scat only for get remote content
- eget: refactoring wget/curl detection
- eget: add support for EGET_BACKEND=curl,wget
- eget: add hack to get headers ever if HEAD is not allowed
- eget: stop recursion with EGET_ vars

* Mon Apr 10 2023 Vitaly Lipatov <lav@altlinux.ru> 3.42.0-alt1
- epm play trueconf: fix libicu require
- epm ei: get real path before epm install (to fix ask about install)
- epm play: add mobirise, lunacy, ungoogled-chromium
- epm: drop less using
- epm play sweethome3d: support for latest version, rewrite repack

* Fri Apr 07 2023 Vitaly Lipatov <lav@altlinux.ru> 3.41.2-alt1
- serv: use is_command instead of direct which
- serv: use service type detection from epm print info --service-manager
- distr_info: use hascommand instead of direct which
- distr_info: add long option --service-manager, fix print info formatting
- distr_info: fix distro-version for ROSAFresh
- distr_info: fix reponame for ALTServer
- distr_info: return from ROSAFresh to ROSA

* Thu Apr 06 2023 Vitaly Lipatov <lav@altlinux.ru> 3.41.1-alt1
- epm play master-pdf-editor: fix download url
- distr_info: vendor rosafresh for ROSAFresh
- epm repack common.sh: implement file path support in filter_from_requires
- epm release-upgrade: fix syntax error

* Thu Apr 06 2023 Vitaly Lipatov <lav@altlinux.ru> 3.41.0-alt1
- remove direct which command using
- epm repack.d/example.sh: improve example
- repack.d/softmaker-freeoffice-2012.sh: don't use erc directly
- repack.d/portproton.sh: add some missed requires (gawk, tar, /usr/bin/convert)
- add compatibility layer (print_command_path, is_command, subst) to pack.d and repack.d
- epm pack/play/repack: add warning about .rpmnew files
- epm repack rustdesk.sh: fix for build nightly release
- epm history: print rpm sessions too
- epm download: fix for download several packages
- epm addrepo: add support for c9f*
- epm repo: add create command (epm repo index --init)
- epm repo comment: remove in favour epm repo disable
- epm play portproton: get latest release from github, not fixed version
- distr_info: print correct version for c9f*
- distr_info fix support for ROSAFresh

* Mon Apr 03 2023 Vitaly Lipatov <lav@altlinux.ru> 3.40.1-alt1
- epm play: add DJV2
- epm.spec: require bash instead of sh

* Fri Mar 31 2023 Vitaly Lipatov <lav@altlinux.ru> 3.40.0-alt1
- epm play: add alivecolors support
- epm play: add freeoffice
- epm addrepo: add astra repos with [arch-=i386]
- erc: use 7z if patool is missed
- erc: add --use-7z and --use-patool
- add prepare_to_eepm.sh
- eget: improve is_url checking
- eget: disable checking for globbing symbol ? in URL
- epm: add -y as --auto alias
- epm: print short help when run without params
- epm prescription: add i586-support
- epm install: don't use --replacepkgs when install only one package
- epm prescription: add nvidia-remove
- epm: add --norepack option
- epm pack: rewrite
- epm repack: move repack stoplist to /etc/eepm/repackstoplist.list
- epm repack generic.sh: skip links
- epm release-upgrade: print info about ALT wiki when update to ALT Sisyphus

* Thu Mar 30 2023 Vitaly Lipatov <lav@altlinux.ru> 3.39.3-alt1
- eget: make correct URL if file part parsed by mask separately
- epm play: add vuescan
- epm play: fix download url for anydesk (according to latest eget)
- epm play: add cuda-z support
- eget: big rewrite
- epm play: add netbeans
- epm ei: add help, rewrite parsing
- epm ei: add support to set Korinf URL
- epm addrepo: add support for AstraLinux

* Wed Mar 29 2023 Vitaly Lipatov <lav@altlinux.ru> 3.39.2-alt1
- epm ei: add fallback to vendor/repo dir
- distr_info: print bug report url
- distr_info: add default repo name (the same like distro version)
- epm download: use eget --latest if mask is not *.something
- epm: allow --dry-run for kernel-update/remove-old-kernels
- epm full-upgrade: skip snap if snap service is not running (ALT bug 45666)
- epm install: add --download-only support for repository packages (via epm download)
- epm download: implement package download for ALT via apt-get install --print-uris
- add epm download --url for apt-rpm and apt-dpkg systems

* Tue Mar 28 2023 Vitaly Lipatov <lav@altlinux.ru> 3.39.1-alt1
- distr_info: add --repo-name, --distro-name, --base-distro-name
- distr_info: add full version for Astra
- distr_info: add long options, rearrange default output

* Mon Mar 27 2023 Vitaly Lipatov <lav@altlinux.ru> 3.39.0-alt1
- epm repo implement enable/disable for ALT
- epm repo list:  add (-a|--all) support (print commented out lines)
- epm repo index/add: big rewrite
- epm repack: skip find requires for update_mpeg in yandex-browser and vivaldi
- epm repack yandex-browser: add fonts-ttf-google-noto-emoji-color require only if it is exists
- epm repo add: add support for various url and dir forms
- epm repo add: add support for short form: 'rpm url component' and use it
- eget: add support for URL in form file:/ or /path
- epm install: add --replacepkgs (and --test for --dry-run case) to rpm -Uvh

* Mon Mar 27 2023 Vitaly Lipatov <lav@altlinux.ru> 3.38.1-alt1
- epm repack unigine-superposition: fix issue with libssl/libcrypto
- epm repack: add initial cnrdrvcups-ufr2-uk
- epm: fix epm version checking
- epm play common.sh: fix checking for available version
- epm repo: add enable/disable support
- epm print: add arch
- epm repo add: add support for dir
- epm repo: implement initial support for create local repo (index,pkgadd,pkgdel,pkgupdate)

* Sun Mar 26 2023 Vitaly Lipatov <lav@altlinux.ru> 3.38.0-alt1
- epm prescription i586-fix: add missed nvidia_glx, primus
- epm repack: many fixes
- epm repack vinteo.desktop: skip lib.req for foreign binaries
- epm prescription common.sh: add is_root, assure_root
- epm play telegram: move repacking to pack.d
- epm play 64Gram: move packing to pack.d
- epm repack liteide.sh: add Conflicts to liteidex
- epm play common.sh: check app version in versioned epm info firstly
- epm repack: add --install support
- epm play common.sh: fix checking if update is needed
- epm full-upgrade: allow skip kernel update (via eepm.conf)
- epm kernel-update: disable remove-old-kernels after update
- eepm.spec: add Requires: apt-scripts (for emergencies)
- print note about autoremove only after epm clean (with caution!)
- epm play --update: skip updating if the package is on hold (see epm mark --help)
- eget: implement --check-mirrors
- epm ei: drop update_url_if_need_mirrored using, we hope eget will helps here
- epm play: drop update_url_if_need_mirrored, we hope eget will helps us
- epm pack: drop update_url_if_need_mirrored, we hope eget will help us
- epm play: drop check_url_is_accessible using
- set BIGTMPDIR and use in cd_to_temp_dir
- epm play ktalk: rename to correct name

* Fri Mar 24 2023 Vitaly Lipatov <lav@altlinux.ru> 3.37.0-alt1
- epm play master-pdf-editor: get package name from site
- epm play: add realvnc-server and realvnc-viewer
- epm repack ipera-mediaserver: drom libQt5 libGL from reqs
- epm tool: add erc and ercat
- eepm.spec: disable AutoReq at all, use direct requires
- epm play unigine-*: move unpacking to pack.d

* Fri Mar 24 2023 Vitaly Lipatov <lav@altlinux.ru> 3.36.2-alt1
- epm repack icq: fix requires (ALT bug 44899)
- epm repack vkteams: fix requires
- epm repack far2l-portable: add package meta info
- epm play wine: add missed wine-etersoft
- epm repack meridius: fix icon name
- epm repack: implement add_requires and use it
- epm repack liteide: fix desktop, add golang requires (ALT bug 45635)
- distro_info: add --glibc-version
- epm play jetbrains-toolbox: rewrite with epm pack
- epm play kyodialog: rewrite with epm pack

* Thu Mar 23 2023 Vitaly Lipatov <lav@altlinux.ru> 3.36.1-alt1
- epm-pack: install PKGFORMAT package after repack
- replace --download-only with --save-only
- epm repack generic.sh: add remove_dir /usr/lib/.build-id
- epm repack: add portproton.sh (add needed requires)
- epm-pack: reset EPMCURDIR as hack

* Thu Mar 23 2023 Vitaly Lipatov <lav@altlinux.ru> 3.36.0-alt1
- epm play: add far2l-portable
- epm-pack: add --verbose support
- epm pack 1c83-client: add support for unpack downloaded tar.gz
- epm install: add --download_only (save after repack) and --direct + --download_only (save before repack)
- epm repack 64Gram: fix name
- epm-sh-functions: hide direct /bin/echo using
- epm repack Autodesk_EAGLE: drop internal libxcb-dri?.so.0 (ALT bug 44898)
- remove CURDIR to EPMCURDIR and export it without override

* Tue Mar 21 2023 Vitaly Lipatov <lav@altlinux.ru> 3.35.1-alt1
- epm pack 1c83-client: fixes
- epm repack rstudio: fix chrome-sandbox
- epm play steam: add install Steam from the repo

* Mon Mar 20 2023 Vitaly Lipatov <lav@altlinux.ru> 3.35.0-alt1
- epm play: rewrite, add applications list support, use app=version form
- add epm pack
- epm play: add initial portproton support
- epm pack: add 1c83-client support
- rewrite all browser-codecs install via epm pack
- epm play opera: rewrite, fix other systems install
- epm play: move wine to play list
- epm repack: add r7-office (with support for 7.3)

* Sat Mar 18 2023 Vitaly Lipatov <lav@altlinux.ru> 3.34.1-alt1
- epm repack codium: fix path to binary
- epm repack rustdesk: fix install pynput
- epm play unigine: fix eget path
- epm repack unigine-superposition: drop patchelf direct req
- epm repack Telegram: fix autoupdate disable
- epm-repack: fix version parsing
- epm play telegram: add support for beta|version, install stable by default
- epm play rstudio: use build according to the distro
- epm play: add 64gram
- epm repack yandex-browser: add require fonts-ttf-google-noto-emoji-color
- epm play: add minecraft-launcher
- add epm moo
- epm-install: add non interactive install task (--auto support)

* Mon Mar 13 2023 Vitaly Lipatov <lav@altlinux.ru> 3.34.0-alt1
- epm prescription wine: fix wine-etersoft support
- epm play: add liteide support
- epm play: add unigine-valley support
- epm play: add unigine-superposition support
- epm play: add codium
- epm play rustdesk: restore pynput-service.py (need python3-module-pynput since it)
- epm play sputnik-browser: disable service
- epm-sh-altlinux: disable warning about x86_64-i586 in task

* Thu Mar 09 2023 Vitaly Lipatov <lav@altlinux.ru> 3.33.0-alt1
- epm repack iproject-client: add requires
- epm: add epmp alias for epm play
- epm-full_upgrade: add support for --no-{epm-play,flatpack,snap}
- epm play yandex-browser: allow install native rpm for other rpm systems than ALT
- add epm ei erc to assure erc
- epm-repolist: add info about --verbose
- epm repack i586-fix: add support for Fedora based distro
- epm repack viber: rewrite
- epm play: add vkcalls support
- epm full-upgrade: disable epm play --update for non ALT Systems
- epm-release_upgrade: fix RockyLinux upgrade
- revert "epm play mssql-server: fix url for rpm"
- epm-history: fix default list
- epm repack zoom.sh: improve packing (ALT bug 44988)
- epm play: add unigine-heaven support

* Tue Feb 28 2023 Vitaly Lipatov <lav@altlinux.ru> 3.32.0-alt1
- epm repack synology-drive: fix install on ALT p10 (try 2)
- /etc/eepm/eepm.conf: add full_upgrade_no_{epm_play,flatpack,snap} to disable during full_upgrade
- epm repack: fix pycharm-professional
- epm print compare: add dpkg support
- epm-history: add --installed/--removed/--updated

* Mon Feb 27 2023 Vitaly Lipatov <lav@altlinux.ru> 3.31.1-alt1
- epm play: add synology-drive support
- epm play: add synology-chat support
- epm repack onlyoffice-desktopeditors: small fixes
- epm repack: add FlashPrint5 support
- epm repack: add iproject-client support

* Fri Feb 24 2023 Vitaly Lipatov <lav@altlinux.ru> 3.31.0-alt1
- update_versions.sh: save eepm version too
- epm history: use journalctl -t apt-get for ALT
- epm-mark: fixes for mark auto/manual with dnf
- epm repack: add domination-client support
- epm play assistant: add warning about dangerous script
- epm repack: fix duplicate links add_bin_commands
- epm play vivaldi-codecs: add error checking
- epm repack common.sh: fixes for paths with spaces
- epm play teams: disabled (no longer be available)
- epm play mssql-server: fix url for rpm
- epm-update: check for available epm version
- epm play: add rocketchat support

* Wed Feb 08 2023 Vitaly Lipatov <lav@altlinux.ru> 3.30.0-alt1
- epm-repack: fix rpm package arch (add --target to rpmbuild)
- epm repack: add iwbdriver support (usable on 32 bit platform only)
- distr_info: add Solus (eopkg) support
- add eopkg package manager support (Solus system)
- epm repack rustdesk: support repacking 1.1.9 and nightly 1.2.0
- epm play rustdesk: allow install nigthly version (latest 1.1.9 as stable)
- pack example eepm.conf
- epm install: don't disable rpm scripts for packages from /etc/eepm/pkgallowscripts.list
- epm install: don't disable rpm scripts for vendors from /etc/eepm/vendorallowscripts.list
- epm play: add assistant, myoffice, r7-office to pkgallowscripts.list to use --scripts by default
- disable AutoReq (exclude shell) and AutoProv
- epm play mssql-server: fix changed download URL for ALT

* Wed Feb 01 2023 Vitaly Lipatov <lav@altlinux.ru> 3.29.1-alt1
- epm-epm_install: allow install a few packages simultaneously
- onefile_eget: add checking for curl too
- epm: add echocmd (special for command print out) and use it in the empty arg error message
- more intrusive advertising of the EPM channel in Telegram
- epm prescription: rewrite all php install scripts
- epm-epm_install: skip interactive for install from stdin
- fix bug with run script in epm() (fix regression from bf3b0a0d1d8fe58a0e905a2d2e4eb7a3e7a35e05)
- epm play teams: fix for other rpm based distro

* Wed Jan 25 2023 Vitaly Lipatov <lav@altlinux.ru> 3.29.0-alt1
- epm repack vkteams: fix packing on Sisyphus (ALT bug 44851)
- epm play vk: fix eget using (ALT bug 44866)
- epm play wine: override wine-common install
- epm-sh-altlinux-contents-index: use /tmp if TMPDIR is empty
- epm play: add aimp
- epm-addrepo: add crb support for Rocky Linux
- epm release-upgrade: add support for RockyLinux
- epm release-upgrade: don't restore repo if the final upgrade is failed
- epm repack fix rustdesk (ALT bug 44888)
- epm repack: fix getting version for AppImage
- distr_info: improve checking for default package manager
- epm release-upgrade: fix upgrade to Sisyphus
- epm play: add vinteo.desktop support
- epm-query: remove extra space after rpm package name in short mode
- epm-mark: add support for hold/unhold
- epm play: add --full-list-all
- epm repack zoom: fix repack (ALT bug 44988)
- epm search: switch to use glob symbols (not regexp)
- epm mark hold/unhold: add support for glob symbols
- epm-mark: add showhold
- epm-mark: big refactoring, add support for deb and dnf based systems
- add epm history command
- epm mark: add support for dnf, zypper, merge, pacman
- epm play librewolf: fix download URL
- epm repack vkteams: improve packing (ALT bug 44851)
- epm: add aliases: find->search, ls->packages

* Sun Jan 08 2023 Vitaly Lipatov <lav@altlinux.ru> 3.28.7-alt1
- epm repack librewolf: install required packages only on ALT
- epm repack Telegram: hide locally created desktop file (ALT bug 42402)
- epm repack meridius: fix packing

* Fri Dec 30 2022 Vitaly Lipatov <lav@altlinux.ru> 3.28.6-alt1
- epm play kyodialog: fix erc req
- epm-sh-functions: call the program internally without bash

* Fri Dec 30 2022 Vitaly Lipatov <lav@altlinux.ru> 3.28.5-alt1
- epm play: add librewolf support
- epm play wpsoffice: get app version from Arch repo

* Wed Dec 28 2022 Vitaly Lipatov <lav@altlinux.ru> 3.28.4-alt1
- epm play: add Kyocera printer driver
- distr_info: add MOC/MeSh support
- tests: add os-release tests
- epm play master-pdf-editor: add MOC support
- epm repack pantum: add libjpeg8 requires

* Mon Dec 26 2022 Vitaly Lipatov <lav@altlinux.ru> 3.28.3-alt1
- epm repack: add gitlab-runner repack
- epm play brave: add support for dev channel, do fallback to beta if release is missed
- epm autoremove: fix on deb systems (eterbug #16189)
- epm play gitlab-runner: repack on ALT
- epm repack trueconf: fix repack on Sisyphus (remove libtbbbind requires missed libhwloc.so.5)

* Fri Dec 23 2022 Vitaly Lipatov <lav@altlinux.ru> 3.28.2-alt1
- epm play: enable install chrome-remote-desktop
- spec: require apt-repo on ALT
- epm-install: restore workaround for install deb packages without apt-get (for old Ubuntu)

* Tue Dec 20 2022 Vitaly Lipatov <lav@altlinux.ru> 3.28.1-alt1
- epm requires: allow show also for non installed packages, improvements
- epm play: add iptvnator (ALT bug 44047)
- epm repack xnview: improve packing requires

* Sat Dec 17 2022 Vitaly Lipatov <lav@altlinux.ru> 3.28.0-alt1
- epm play r7office: fix install icons and associations (ALT bug 44093)
- epm repack teamviewer: fix packing
- epm repack rstudio: fix packing
- epm repack meridius: remove unused discord integration (ALT bug 44251)
- epm install: add --interactive support
- epm ei: ask before install a package
- epm play trueconf: drop unneeded workaround for install with --noscripts
- epm requires: add support for --short
- epm install: add workaround for --noscripts when using apt for additional requires

* Fri Dec 16 2022 Vitaly Lipatov <lav@altlinux.ru> 3.27.6-alt1
- epm play ktalk: fix package name (ktalk2 now) (ALT bug 44230)
- epm repack: clean created tmp dir
- epm repack: fixes for ktalk (ALT bug 43486)
- epm play: fix print description

* Fri Dec 16 2022 Vitaly Lipatov <lav@altlinux.ru> 3.27.5-alt1
- distr_info: add --full-version
- distr_info: fix Orel/orel checking for AstraLinux
- epm repack vkteams: fix packing
- epm play: add VK messenger
- epm repack vkteams: prevent local .desktop creating (ALT bug 43779)
- epm repack icq: prevent local .desktop creating (ALT bug 44250)
- epm repack: ignore mono autoreq in generic-appimage.sh (ALT bug 43993)

* Thu Dec 15 2022 Vitaly Lipatov <lav@altlinux.ru> 3.27.4-alt1
- remove dot in the end of wiki URL
- epm play yandex-browser-codecs-ffmpeg-extra: fix repack
- epm play: check if need update repo before install
- epm play: use trap EXIT to remove tmp files
- epm play pycharm-professional: fix install (ALT bug 44010)
- epm play: print description only for applications with supported arch (ALT bug 43932)
- epm play meridus: add support for install a given version
- epm play: update flyview install
- epm play flyview-server: add postinstall todo
- epm repack: add support for pantum
- epm repack brave-browser: fix repacking with broken cpio 2.13
- epm repack: add support for brscanads2200ads2700w
- epm repack: add libappindicator-gtk3 requirements for rustdesk
- epm repack zoom: fix missed libffmpeg.so (ALT bug 44533)

* Thu Oct 27 2022 Vitaly Lipatov <lav@altlinux.ru> 3.27.3-alt1
- epm repack spotify-client: fix icon packing error

* Sat Oct 15 2022 Vitaly Lipatov <lav@altlinux.ru> 3.27.2-alt1
- epm repack pycharm-professional: rename icons to pycharm-pro
- epm(): allow use it when run with pipe
- epm repack pycharm-professional: fix packing
- epm play flyview-client: fix package name
- epm repack: fix icq packing
- epm play okular-csp: remove repo also
- epm repack ipera-client: filter out requires for embedded libs
- eget: add --second-latest support
- epm play opera: improve download latest available Linux version

* Mon Oct 03 2022 Vitaly Lipatov <lav@altlinux.ru> 3.27.1-alt1
- epm repack Telegram: add Conflicts: telegram-desktop-binary
- epm epack pycharm-professional: fix version 2022.2.2 packing
- epm repack chromium-gost-stable: fix Name and Generic Name
- google-chrome-stable: fix Name and Generic Name
- epm repack chromium-gost-stable (ALT bug 43760)
- epm repack wps-office: drop /usr/share/desktop-directories/wps-office.directory (ALT bug 43751)
- epm play assistant: fix retrieving of a package URL

* Mon Sep 19 2022 Vitaly Lipatov <lav@altlinux.ru> 3.27.0-alt1
- epm play: add RStudio support (ALT bug 43794)
- epm full-upgrade: add update for flatpak and snap packages
- epm: force disable verbose in quiet mode
- epm repack slack: fix packing (ALT bug 43718)
- epm repack: fix ipera-client (ALT bug 43761)
- epm repack: fix ipera-mediaserver (ALT bug 43762)
- epm repack onlyoffice-desktopeditors: pack icons (ALT bug 43713)

* Wed Sep 14 2022 Vitaly Lipatov <lav@altlinux.ru> 3.26.10-alt1
- epm play: add meridius
- fix non_interactive options
- epm repack wps-office.sh: remove /etc/xdg/menus (ALT bug 43751)
- epm repack spotify-client.sh: fix icon name (ALT bug 43720)
- epm play yandex-disk: install also yandex-disk-indicator
- github testsuite.yml: don't use yander mirror
- epm play: add pycharm pro
- epm play: improve pycharm (ALT bug 43613)

* Wed Sep 07 2022 Vitaly Lipatov <lav@altlinux.ru> 3.26.9-alt1
- epm play: add Flyview (Ipera) server
- epm play wpsoffice: fix return
- epm-repack: fix packing dirs with spaces
- epm play common.sh: fix typo (ALT bug 43706)
- epm play assistant: add support for aarch64
- epm repack teamviewer: add libminizip require (ALT bug 43723)

* Sat Sep 03 2022 Vitaly Lipatov <lav@altlinux.ru> 3.26.8-alt1
- epm play: add wpsoffice
- update embedded eget
- epm repack common.sh: fix pack_dir
- epm play: add FlyView client

* Sat Aug 27 2022 Vitaly Lipatov <lav@altlinux.ru> 3.26.7-alt1
- epm repack fix pycharm-community on Sisyphus
- epm requires: filter out rpmlib(*  for rpm
- epm play: add trueconf client support

* Fri Aug 26 2022 Vitaly Lipatov <lav@altlinux.ru> 3.26.6-alt1
- epm-epm_install: support mirrors
- epm play master-pdf-editor: allow install on ALTLinux (ALT bug 43621)
- epm play r7office: add support for many distro
- epm play assistant: allow install on ALTServer
- epm play myoffice: enable package scripts for removing too (ALT bug 43626)
- epm repack common.sh: fix remove_dir (ALT bug 43613)
- epm repack atom-beta.sh: fix (ALT bug 43614)

* Thu Aug 25 2022 Vitaly Lipatov <lav@altlinux.ru> 3.26.5-alt1
- epm play: add VK Teams support
- epm repack icq: fix description
- epm repack skypeforlinux: fix packing (ALT bug 43615)
- epm repack: fix packing scripts
- epm-addrepo: fix typo (eterbug #15852)
- epm repack common.sh: set PRODUCTDIR to PRODUCTCUR if empty
- epm play: rewrite atom downloading and packing, add atom and atom beta support

* Mon Aug 22 2022 Vitaly Lipatov <lav@altlinux.ru> 3.26.4-alt1
- change AstraLinux to AstraLinuxCE/SE

* Mon Aug 22 2022 Vitaly Lipatov <lav@altlinux.ru> 3.26.3-alt1
- epm play: hide sputnik-browser (ALT bug 15741)
- epm play: add Master PDF Editor
- epm repack: fix /opt packing

* Sat Aug 20 2022 Vitaly Lipatov <lav@altlinux.ru> 3.26.2-alt1
- add epm --short --version
- epm-autoremove: enable real autoremove on yum based systems
- fix $@ using for set vars (eterbug 15846)
- epm repack icq: fix for ignore empty download
- epm full-upgrade: do fatal on errors
- epm play: return 0 if a package is already installed from the repo

* Fri Aug 19 2022 Vitaly Lipatov <lav@altlinux.ru> 3.26.1-alt1
- add epm play virtualhere
- more strong distro versions

* Thu Aug 18 2022 Vitaly Lipatov <lav@altlinux.ru> 3.26.0-alt1
- fix: epm-download: always download rpm packages on ALT directly
- epm play: add slack support
- big revert "fix quotes in format strings"

* Thu Aug 18 2022 Vitaly Lipatov <lav@altlinux.ru> 3.25.1-alt1
- epm repack icq: fix URL, ignore empty download
- epm repack yandex-browser: fix provides
- add epm play jetbrains-toolbox

* Thu Aug 18 2022 Vitaly Lipatov <lav@altlinux.ru> 3.25.0-alt1
- epm repack: always set Epoche: 100 to override repository package
- epm-search: fix support regexp not for apt only
- epm-download: always download rpm packages on ALT directly
- epm-tool: add json command support
- epm play: add pycharm support
- epm play: add icq support

* Tue Aug 16 2022 Vitaly Lipatov <lav@altlinux.ru> 3.24.3-alt1
- epm_query_file: fix --short query for rpm
- epm-query: fix --short query on rpm
- fix docmd using (remove extra quotes)

* Tue Aug 16 2022 Vitaly Lipatov <lav@altlinux.ru> 3.24.2-alt1
- fix quotes in format strings

* Tue Aug 16 2022 Vitaly Lipatov <lav@altlinux.ru> 3.24.1-alt1
- epm-check_updated_repo: stop autoupdate repo info (too buggy)
- epm play mssql-server: add Debian/Ubuntu support
- epm-sh-functions: docmd/sudorun: use eval to handle env
- epm install: separate install command for apt-dpkg and apt-rpm

* Mon Aug 15 2022 Vitaly Lipatov <lav@altlinux.ru> 3.24.0-alt1
- epm play yandex-browser: add checking for yandex-browser-stable package from ALT repo
- epm play opera: fix missed eget
- epm play gitlab-runner: fix download on deb systems
- epm-sh-functions: sudo -- don't allow vars, revert to just sudo
- epm: add ACCEPT_EULA=y for install deb packages in non interactive mode
- epm repack: set EEPM vendor for repacked packages
- epm play geogebra: fix download on deb systems
- epm play vivaldi: add snapshot support
- epm(): run the script via bash

* Mon Aug 15 2022 Vitaly Lipatov <lav@altlinux.ru> 3.23.4-alt1
- epm play: add support for opera beta and opera developer

* Mon Aug 15 2022 Vitaly Lipatov <lav@altlinux.ru> 3.23.3-alt1
- epm-release_upgrade: remove conflicts branding file before upgrade
- epm-repack: add support for EPM_REPACK_SCRIPTS_DIR
- epm play anydesk: no strict version
- epm play: add opera support

* Fri Aug 12 2022 Vitaly Lipatov <lav@altlinux.ru> 3.23.2-alt1
- distr_info: add --codename support
- epm: repo addkey support (add gpg key for a repo)
- epm play: add rustdesk support
- epm play: add Okular GOST support

* Fri Aug 12 2022 Vitaly Lipatov <lav@altlinux.ru> 3.23.1-alt1
- epm play ktalk: add pre requires (ALT bug 42558)
- common.sh: create shell wrapper with shebang (KDE runs Exec via execvp) (ALT bug 42641)
- epm repack: fix shebang for obsidian and chromium-gost-stable
- epm-query_file: follow a link ever if the link is not from a package

* Thu Aug 11 2022 Vitaly Lipatov <lav@altlinux.ru> 3.23.0-alt1
- epm-repack: fix package name-version before convert
- epm play Telegram: restore Conflicts: telegram-desktop
- epm-repack: on deb convert to an intermediate rpm package if we have repack.d rules
- epm play.d/common.sh: use mirror.eterfund for eepm.ru too
- distr_info: add error about unknown option
- epm play: allow direct run the scripts
- epm play sputnik-browser: cleanup, add verbose checking URI accessible
- epm play assistant: add URI checking and fix download on Ubuntu
- epm repack: use BIGTMPDIR conception (ALT bug 43491)

* Wed Aug 10 2022 Vitaly Lipatov <lav@altlinux.ru> 3.22.3-alt1
- epm play: add MyOffice support
- epm repack.d: fix quotes
- epm-download: fix permissions for downloaded file
- epm install/repack: big refactoring to support rpm/deb platform in common way
- epm-install: check if install by command
- epm play: add mirror check for yandex-browser-codecs-ffmpeg-extra

* Sun Aug 07 2022 Vitaly Lipatov <lav@altlinux.ru> 3.22.2-alt1
- repack.d/common.h: skip *_file/dir with empty arg
- repack.d/common.h: add filter_from_requires function
- add repack.d/rudesktop.sh
- epm repack.d: use filter_from_requires

* Sun Aug 07 2022 Vitaly Lipatov <lav@altlinux.ru> 3.22.1-alt1
- epm play rudesktop: fix eget using
- epm play assisant: fix locale for cyrillic URL
- epm-repofix: fix for Sisyphus
- epm play: add gitlab-runner install
- epm play code: fix link creating
- epm play: fix sublime-text packing

* Sat Aug 06 2022 Vitaly Lipatov <lav@altlinux.ru> 3.22.0-alt1
- generic-appimage.sh: drop MacOS only catalina dir (fix for balenaEtcher)
- distr_info: strip long version for ALT Workstation
- epm checkpkg: add --all support
- epm play: add --force for --update support
- epm play: add --list-installed-packages
- repack.d/generic.sh: more common python -> python2 shebang suport
- epm play: add signal messenger support (thanks, george@)
- epm autoorphans: skip packages installed via epm play

* Mon Aug 01 2022 Vitaly Lipatov <lav@altlinux.ru> 3.21.8-alt1
- eget: fix making file url from site url and filename
- eget: add --check support for check url if accessible
- play.d/common.sh: use eget --check in check_url_is_accessible
- play.d/common.sh: add update_url_if_need_mirrored
- epm play yandex-browser: use mirror.eterfund.org as mirror too

* Sun Jul 31 2022 Vitaly Lipatov <lav@altlinux.ru> 3.21.7-alt1
- epm-install: yum does not support --allowerasing
- don't expand package names on ROSA

* Sat Jul 30 2022 Vitaly Lipatov <lav@altlinux.ru> 3.21.6-alt1
- epm-autoremove: add --auto support for apt
- epm-remove: add missed --auto support for apt
- epm-install: add --allowerasing for yum/dnf install
- epm-query: don't use Epoche for hi level form
- distr_info: use RELS name for ROSA Server, fixes for ROSA
- eepm.spec: provides/obsoletes epm only on ALT

* Thu Jul 28 2022 Vitaly Lipatov <lav@altlinux.ru> 3.21.5-alt1
- epm-sh-functions: add sudo_allowed
- epm-filelist: fix sudo checking
- zypper: add --non-interactive support
- epm-install: always use apt for install deb packages

* Wed Jul 27 2022 Vitaly Lipatov <lav@altlinux.ru> 3.21.4-alt1
- distr_info: add support for Debian GNU/Linux
- epm print: disable name from package name guessing
- epm-addrepo: add support for install powertools on RHEL family

* Tue Jul 26 2022 Vitaly Lipatov <lav@altlinux.ru> 3.21.3-alt1
- epm-check: add support for --auto and --verbose
- epm-install: revert to old .deb install way

* Tue Jul 26 2022 Vitaly Lipatov <lav@altlinux.ru> 3.21.2-alt1
- distr_info: fix for RHEL
- distr_info: stop detect snappy
- epm-install: always use apt-get for install .deb file packages
- epm print: fix print name/version/release by string

* Tue Jul 26 2022 Vitaly Lipatov <lav@altlinux.ru> 3.21.1-alt1
- epm play wine: remove wine-gl and wine-twain packages
- epm-install: apt need ./ path for install deb packages
- epm play yandex-browser: add fallback for yandex-browser source URL

* Mon Jul 25 2022 Vitaly Lipatov <lav@altlinux.ru> 3.21.0-alt1
- epm-update: cd / before apt-get update
- distr_info: improve override support
- epm-print: fix arg for distr_info
- epm-check: add check_updated_repo before fix
- epm-install: use apt-get install as fallback when install files with dpkg
- epm repack: fix repack/install rpm on a deb system
- epm-query-file: fix --short for apt
- epm-sh-functions: disable eatmydata using

* Tue Jul 19 2022 Vitaly Lipatov <lav@altlinux.ru> 3.20.0-alt1
- epm play: skip update for hidden packages
- epm play.d: add rudesktop support
- epm-full-upgrade: add epm clean after all
- distr_info: big OS detection rewrite (based on /etc/os-release)
- epm-release_upgrade: allow upgrade/downgrade to c9
- epm-print: fix typo with rpm_query_package_format-field

* Sun Jul 17 2022 Vitaly Lipatov <lav@altlinux.ru> 3.19.4-alt1
- epm play assistant: parse site page to get download link
- epm play edge: add support for stable, beta and dev install
- epm play: refactoring
- epm-provides: fix for installed deb package
- epm-print: major rewrite for deb support

* Sat Jul 16 2022 Vitaly Lipatov <lav@altlinux.ru> 3.19.3-alt1
- distr_info: add ROSA/7 with yum support
- epm-repolist: dnf/yum: be verbose only when --verbose
- play/common.sh: add version checking
- epm-play: add --installed-version and --package-name support
- play.d/ktalk.sh: fix package name
- play.d/sputnik-browser.sh: use url from b2c-distrs channel

* Fri Jul 08 2022 Vitaly Lipatov <lav@altlinux.ru> 3.19.2-alt1
- pack_in_onefile.sh: use epm_main/serv_main functions for the main code
- use return instead of exit in functions
- epm play: add snap4arduino support (thanks, neurofreak@!)
- epm play: add draw.io support (thanks, Ilya Demyanov!)
- epm play: fix sublime download link
- repack.d/draw.io: add drawio and draw.io commands to /usr/bin
- distr_info: fix ROSA support

* Wed Jun 29 2022 Vitaly Lipatov <lav@altlinux.ru> 3.19.1-alt1
- epm repack: fix mssql-server install (ALT bug 42639), tested in hasher
- egrep -> grep -E
- epm repack: improve zoom repack
- epm play brave: install stable branch by default (beta or nightly as alternative)
- epm-upgrade: return error status if there are no packages for upgrade
- distr_info: detect kvm without systemd
- repack.d/Telegram.sh: fix icons download
- epm-query: fix removing packages with serial
- add epm repo comment
- epm release-upgrade: fixes

* Wed Apr 27 2022 Vitaly Lipatov <lav@altlinux.ru> 3.18.6-alt1
- prescription/php8.sh: fix upgrade
- repack.d/generic.sh: install rpm-build-python3 for build packages with python code
- epm-play: make --short list the same like full (ALT bug 42566)
- epm repack.d: don't use patchelf --add-rpath (missed in old patch-elf)
- epm repack mssql-server.sh: fix packing (ALT bug 42559)

* Fri Apr 22 2022 Vitaly Lipatov <lav@altlinux.ru> 3.18.5-alt1
- epm-update: fix error code in epm-update

* Fri Apr 22 2022 Vitaly Lipatov <lav@altlinux.ru> 3.18.4-alt1
- epm play sublime: fix download URL
- epm repack: fix onlyoffice-desktopeditors

* Fri Apr 22 2022 Vitaly Lipatov <lav@altlinux.ru> 3.18.3-alt1
- add epm tool command for call embedded tools like eget or estrlist
- epm play yandex-browser-codecs-ffmpeg-extra: use eget for download
- use epm tool eget instead of EGET variable
- epm repack AppImage: fix path to AppRun
- epm repack: fix fix_chrome_sandbox return code
- epm play: chrome-remote-desktop.sh: disable script
- epm repack zoom: small improvements

* Tue Apr 19 2022 Vitaly Lipatov <lav@altlinux.ru> 3.18.2-alt1
- epm-sh-functions: fix which command detection (deb based distro related)

* Tue Apr 19 2022 Vitaly Lipatov <lav@altlinux.ru> 3.18.1-alt1
- add check for sed, which and grep commands
- drop extra requires

* Mon Apr 18 2022 Vitaly Lipatov <lav@altlinux.ru> 3.18.0-alt1
- epm install/repack: add AppImage support
- epm repack: drop using fakeroot during repack to rpm
- epm repack: set TMPDIR if missed, set _allow_root_build in temp. .rpmmacros
- epm play: add ktalk support
- epm repack: fix_chrome_sandbox: set 4711 permissions
- epm repack: fix error code
- epm play/repack: big rules cleanup
- epm play: add duplicati support
- epm play vivaldi: fix download (ALT bug 42477)

* Fri Apr 15 2022 Vitaly Lipatov <lav@altlinux.ru> 3.17.3-alt1
- epm play: allow --remove for scripts (f.i., wine)
- epm-sh-functions: add URL described how to tune sudo
- update eget to 0.5.5
- epm play: add Sublime Text 4 support
- epm play telegram: add Group to the package

* Thu Apr 14 2022 Vitaly Lipatov <lav@altlinux.ru> 3.17.2-alt1
- epm-query: add -- after options, fix query --short for rpm
- epm play vivaldi-codecs-ffmpeg-extra: fix package name

* Thu Apr 14 2022 Vitaly Lipatov <lav@altlinux.ru> 3.17.1-alt1
- distr_info: interpret RedHatEnterpriseLinuxServer as RHEL
- epm play code: fix desktop file (ALT bug 42391)
- epm play brave: install beta by default (nightly as alternative)
- epm play vivaldi: add support for snapshot install
- epm play: allow subcommands without -- prefix
- distr_info: fix AstraLinux detection
- distr_info: add support for arm64 debian arch
- epm repack zoom: fix chrome-sandbox SGID (ALT bug 42412)
- epm play: add vivaldi-codecs-ffmpeg-extra
- distr_info: exclude pp10 possibility
- epm provides: more clean output for deb
- epm repack anydesk: fix requires (ALT bug 42403)
- epm play geogebra: fix install on i586 (ALT bug 42404)
- epm play zoom: fix install on i586 (ALT bug 42405)

* Thu Apr 07 2022 Vitaly Lipatov <lav@altlinux.ru> 3.17.0-alt1
- epm play yandex-browser: still update beta version if it is installed
- epm download: use downloaded name, not URL basename
- distr_info: add ALT MED72 support
- epm play: fix remove package for brave, chromium-gost and xnview
- epm play anydesk: force get 6.1.* packages, fix repack
- epm play: skip --update if the package is not installed
- epm play: implement list of installed packages via package manager
- epm: allow -v only for empty command
- epm play: cleanup downloading

* Thu Apr 07 2022 Vitaly Lipatov <lav@altlinux.ru> 3.16.10-alt1
- epm play assistant: add support for aarch64
- epm-play: check installed-app file before removing
- distr_info: check os-release and lsb-release after it
- distr_info: use only major part of a version (8.5 -> 8)
- epm play mssql-server: support --auto (--non-interactive)
- split common functions from common-chromium-browser.sh to chromium.sh
- epm repack Telegram: add icons, remove Updater
- epm repack: add initial spnxclient support

* Sun Apr 03 2022 Vitaly Lipatov <lav@altlinux.ru> 3.16.9-alt1
- epm play: sort installed apps, return status for update
- epm play: refactoring, fix tamtam, sputnik, chromium-gost install

* Sat Apr 02 2022 Vitaly Lipatov <lav@altlinux.ru> 3.16.8-alt1
- distr_info: improve default output (distro info)
- epm prescription wine: fix alt detection
- epm prescription: fix php8 install
- epm play: check for a script in prescription.d also, add --list-scripts for list prescription.d scripts
- epm prescription: implement via epm play functions
- epm prescription wine: fix for 32-bit system
- epm prescription: fix i586-fix/i586-remove
- epm play: drop obsoleted i586-wine-vanilla, i586-wine-etersoft, i586-wine

* Thu Mar 31 2022 Vitaly Lipatov <lav@altlinux.ru> 3.16.7-alt1
- epm repack Telegram: add telegram-desktop link
- epm-play: add --quiet support, rewrite help

* Wed Mar 30 2022 Vitaly Lipatov <lav@altlinux.ru> 3.16.6-alt1
- epm play: add Obsidian support
- epm play code: add version support (f.i. epm play code 1.42.1)
- distr_info: base distro name for ALT is alt
- distr_info: add support for ALT SPWorkstation

* Mon Mar 28 2022 Vitaly Lipatov <lav@altlinux.ru> 3.16.5-alt1
- epm repack code: move to /opt
- add support for ALTServer distro

* Mon Mar 28 2022 Vitaly Lipatov <lav@altlinux.ru> 3.16.4-alt1
- epm-full_upgrade: run commands separately
- epm play: refactor yandex-browser-codecs packing
- add support for epm play yandex-browser beta
- epm play: add --installed support, cleanup

* Mon Mar 28 2022 Vitaly Lipatov <lav@altlinux.ru> 3.16.3-alt1
- epm-play: fix description
- epm-download: implement for apt-get
- eepm: fix build: drop link to cerv

* Sun Mar 27 2022 Vitaly Lipatov <lav@altlinux.ru> 3.16.2-alt1
- epm repack: rename common.sh to generic.sh
- add patchelf to eepm-repack
- ci testsuite: install rpm-build-intro for build
- epm play: improve list and description out
- epm prescription: improve list

* Sat Mar 26 2022 Vitaly Lipatov <lav@altlinux.ru> 3.16.1-alt1
- tools_json: don't req gawk directly
- repack: update install_deps for chromium based browsers, use it for vivaldi

* Sat Mar 26 2022 Vitaly Lipatov <lav@altlinux.ru> 3.16.0-alt2
- update check_reqs.sh script, fix extra requires
- pack missed play.d

* Sat Mar 26 2022 Vitaly Lipatov <lav@altlinux.ru> 3.16.0-alt1
- move play files to play.d
- pack yandex-browser-stable (ALT bug 42238)
- epm-repofix: fix static apt-repo require
- epm-removerepo: fix removing repo by mask
- epm-play: fix SUDO for play scripts
- epm play mssql-*: add AstraLinux support
- epm repack: add fix_chrome_sandbox and use it
- epm repack: fix zoom linking
- epm play: rewrite geobra install

* Wed Mar 23 2022 Vitaly Lipatov <lav@altlinux.ru> 3.15.3-alt1
- spec: fix pkg system checking
- epm play: forbid install chromium-gost if it is already installed from the repo (ALT bug 41898)
- epm-full_upgrade: also run epm play --update all
- epm repo: add workaround for AstraLinux (add-apt-repository is broken)
- epm repack: fix anydesk repacking
- add EPM_VERBOSE support and allow verbose for repack scripts

* Sun Mar 20 2022 Vitaly Lipatov <lav@altlinux.ru> 3.15.2-alt1
- epm play: fix Autodesk Eagle install
- epm play eagle: add downloading workaround via IPFS
- epm play teamviewer: fix repacking

* Sun Mar 20 2022 Vitaly Lipatov <lav@altlinux.ru> 3.15.1-alt1
- glusterfs*.sh: fix returned error code (ALT bug 41429)
- epm-play: export SUDO for scripts
- epm play assistant: update version to 4.8
- epm play: add alternatives xbrowser/x-www-browser and webclient provides for all browsers
- epm play: update sputnik-browser to 5.6
- epm play: do correct repack for brave browser
- epm play scripts: cleanup
- epm play: move all chrome based browser code to the common file
- epm play: fix permissions (The Teams did not start)
- epm play geogebra
- epm play webex (ALT bug 42115)

* Sat Mar 19 2022 Vitaly Lipatov <lav@altlinux.ru> 3.15.0-alt1
- epm play: add R7 Office from the official site
- spec: drop ALT specific cases, use rpm-build-intro
- epm play xnview: remove libs embedded in Plugins
- epm-release_upgrade: add support for migrate from CentOS/8 to RockyLinux/8
- epm-release_upgrade: add migrate to Oracle Linux and CentOS Stream
- epm-repolist: allow args on ALT
- distr_info: add RockyLinux and OracleLinux support
- epm-release_upgrade: improve fix CentOS/8 repo
- distr_info pkgtype: add package type autodetect by package manager
- distr_info pkgmanager: detect package manager by commands in the system
- distr_info: add Alma Linux support
- epm play assistant: update version to 4.7
- epm-restore: fix for python_version <= 2.7
- epm-query_file: fix on deb systems
- epm qf: always use full path for rpm --query
- epm-release_upgrade: install systemd-settings-disable-kill-user-processes only if missed
- distr_info: add ALTServer support
- epm play: add Atom support
- epm-checkpkg: fix message
- epm play edge: fix binary interpreter (ALT bug 41921)
- epm play skype: set SUID for chrome-sandbox if userns_clone is not supported (ALT bug 41599)
- epm play zoom: fix repack (ALT bug 41775) (ALT bug 41954)
- epm play: add mssql-tools install
- epm-repack: allow multidigital versions
- epm play yandex-browser: add install yandex-browser-beta-codecs-ffmpeg-extra (ALT bug 40113)
- epm repack yandex-browser-beta.sh: improved

* Mon Dec 20 2021 Vitaly Lipatov <lav@altlinux.ru> 3.14.7-alt1
- add epm play mssql-server

* Thu Dec 16 2021 Vitaly Lipatov <lav@altlinux.ru> 3.14.6-alt1
- epm play: add initial --update [receipt|all] support (do update in any case as for now)
- distr_info: add FedoraLinux support (Fedora 35)
- prescriptions: remove -x
- distr_info: add openSUSE support
- skip eepm-yum packing on yum based systems
- epm-check_updated_repo: disable check if we never do apt-get update
- epm-install: pacman no more support --force

* Fri Dec 10 2021 Vitaly Lipatov <lav@altlinux.ru> 3.14.5-alt1
- epm-Upgrade: pass args to epm-upgrade
- yum: update supported actions
- move repo fix code from release_upgrade to repofix
- epm-repo: add epm repo switch <repo> command
- epm repack Telegram: add /usr/bin/Telegram command
- epm play: add XnViewMP support
- epm repack zoom: drop embedded libs from reqs
- epm removerepo: error if there is an option as arg

* Thu Oct 28 2021 Vitaly Lipatov <lav@altlinux.ru> 3.14.4-alt1
- eget: add / in the end of URL to avoid redirect

* Thu Oct 28 2021 Vitaly Lipatov <lav@altlinux.ru> 3.14.3-alt1
- sputnik-browser.sh: fix removing (ALT bug 41226)
- epm play viber: remove versioned libtiff5 require (ALT bug 41224)
- epm-release_upgrade: don't restart system-logind after install systemd-settings-disable-kill-user-processes
- epm-release_upgrade: don't install apt-conf-branch if apt-conf-branch-* is already installed
- epm-upgrade: don't allow unknown options (ALT bug 41225)

* Mon Oct 25 2021 Vitaly Lipatov <lav@altlinux.ru> 3.14.2-alt1
- epm-epm_install: don't need distro-info since 3.14.1
- move nvidia-clean-drivers to epm remove-old-kernels
- google-chrome-stable.sh: fix icon packing
- chromium-gost-stable.sh: cleanup
- google-chrome-stable.sh: don't pack menu file
- epm-play: fix removing from the list
- epm-sh-functions: wait after error when under screen
- epm play: add sputnik-browser

* Fri Sep 10 2021 Vitaly Lipatov <lav@altlinux.ru> 3.14.1-alt1
- epm-kernel_update: add kernel update for dnf-rpm
- epm-query-file: cleanup, print all symlinks chain
- epm-autoorphans: do update too
- epm: add epm purge alias for epm remove
- repack chromium-gost-stable.sh: small fixes
- epm: add --force-yes support
- epm-release-upgrade: pass --auto and --force-yes to epm upgrade/downgrade
- epm-release_upgrade: skip error on empty package list
- epm-upgrade: add support for upgrade installed packages (and package files, with -F)
- epm-downgrade: downgrade only installed packages (file packages with --oldpackage)
- always pack and use internal distr_info

* Mon Sep 06 2021 Vitaly Lipatov <lav@altlinux.ru> 3.13.3-alt1
- epm-release_upgrade: add downgrade after upgrade to Sisyphus
- epm-autoorphans: upgrade before run autoorphans
- epm-autoremove: small fix
- epm-downgrade: fix downgrade a package
- distr_name: update to 2.6
- pass name/version to distro_info
- pack eepm-yum only on ALT

* Sat Sep 04 2021 Vitaly Lipatov <lav@altlinux.ru> 3.13.2-alt1
- separate 'installed' from 'query' command
- epm-release_upgrade: mute screen checking
- epm-upgrade: restore repo list after error
- epm reposave: fix run under user
- epm dedup: fix rpm -e remove for common removing
- add --force to epm-remove (pass packages to apt in any case) and use it in autoorphans

* Fri Sep 03 2021 Vitaly Lipatov <lav@altlinux.ru> 3.13.1-alt1
- require /usr/bin/rpmbuild, not rpm-build package
- epm-release_upgrade: say install screen only it is not installed yet
- epm: fix parse options after main command
- epm: add separated release_downgrade command
- epm play sferum: add to the list
- epm-removerepo: check for a full string
- epm release-upgrade: install altlinux-release-* if needed
- epm upgrade: fix removing repo after upgrade
- epm: drop direct arg for info command

* Thu Sep 02 2021 Vitaly Lipatov <lav@altlinux.ru> 3.13.0-alt1
- big arg parsing rewrite
- epm-release_upgrade: add checking for local console, for screen using, for logind
- epm release-upgrade: try replace altlinux-release-sisyphus if target distro is not Sisyphus
- epm-reposave: fix bug with repo settings
- epm-query: fix query file output (fix --short support)
- epm-removerepo: restore remove all

* Wed Sep 01 2021 Vitaly Lipatov <lav@altlinux.ru> 3.12.0-alt1
- epm-query_file: allow --short in the same manner as usual
- play anydesk.sh: update for their updated site
- add epm play sferum
- add epm play steam (but hidden from play list)
- epm-play: add --short support
- epm-search: search in epm play --list-all too
- rewrite set_sudo (add return status, don' fail SUDO if nofail arg is there)
- epm play: drop Install word from descriptions (exclude true prescriptions)
- serv: separate enable/disable and on/off
- serv: add --short support for lists
- serv: don't use sudo for systemd if it is not needed
- add serv exists for check of service existence
- epm release-upgrade: try be assured we have dm service is enabled
- epm-play: don't list i586- only prescriptions

* Mon Aug 30 2021 Vitaly Lipatov <lav@altlinux.ru> 3.11.2-alt1
- fix sudorun
- add 'epm repo Add' command (do update after add)

* Sun Aug 29 2021 Vitaly Lipatov <lav@altlinux.ru> 3.11.1-alt1
- epm-downgrade: use epm-upgrade for apt-rpm PMTYPE, instead of direct apt-get dist-upgrade
- fix sudocmd using (don't quote command with args)
- epm-downgrade: fix downgrade to a task

* Sat Aug 28 2021 Vitaly Lipatov <lav@altlinux.ru> 3.11.0-alt1
- check sudo only when needed
- epm print: use local file for query_package_field only if it has .rpm extension
- epm-play: allow pass package name when --remove
- epm-epm_install: add distro_info and eepm if we try install epm or eepm package

* Thu Aug 26 2021 Vitaly Lipatov <lav@altlinux.ru> 3.10.5-alt1
- ignore dot part of the version for ALT (9.0 -> p9)
- epm-release_upgrade: drop p9.x support
- epm-autoremove: fix run autoremove
- epm-release_upgrade: fix messages
- epm-removerepo: fix remove repo status (warning about empty grep)
- set distro_info >= 2.5

* Thu Aug 26 2021 Vitaly Lipatov <lav@altlinux.ru> 3.10.4-alt1
- epm-repolist: --quiet support
- epm search-file: fix error introduced by the new repolist code, add --quiet support
- epm-removerepo: fix after new repolist

* Thu Aug 26 2021 Vitaly Lipatov <lav@altlinux.ru> 3.10.3-alt1
- epm-autoremove: fix bug with next cycle in direct mode
- epm-repolist: improve repolist
- epm-removerepo: improve remove repo by mask
- allow uninitialized sudo with password too (for interactive run)
- epm-whatdepends: allow --short mode, disable verbose mode by default

* Tue Aug 24 2021 Vitaly Lipatov <lav@altlinux.ru> 3.10.2-alt1
- add epmwd alias for epm wd command
- epm-autoorphans: add confirm step before removing
- epm-autoremove: big rewrite, add confirm before removing
- epm-autoremove: add i586-libs, debuginfo, devel, gem, ruby support
- epm-restore: add requirements/coverage.txt support
- epm-epm_install: install distro_info before eepm (on ALT)
- epm restore: add perl requirements generation by META.yml
- epm-restore: generate perl requires in perl(name.pm) form
- epm-restore: rewrite perl requires without shyaml (via perl Makefile.PL PRINT_PREREQ=1)
- epm-play: print fatal error if there is error during install
- epm-release_upgrade: don't touch apt-conf and alt-release during update to p10
- epm-release_upgrade: make dist-upgrade before start upgrade to p10 (see altbug# 40805)
- epm-play: pass an additional args to the scripts
- epm-release_upgrade: support upgrade from p9.1 and p9.2
- add epm play wine script (supports new wine with new package naming scheme install)

* Mon Aug 16 2021 Vitaly Lipatov <lav@altlinux.ru> 3.10.1-alt1
- epm-repack: get tarball version after some prefix only
- cleanup Telegram receipts
- epm play: add SweetHome3D support (hidden for now)
- epm-release_upgrade: allow update from p9.1 and p9.2

* Sun Aug 15 2021 Vitaly Lipatov <lav@altlinux.ru> 3.10.0-alt1
- distro_info: fix p10 name
- epm-release_upgrade: set distbranch priority before apt update
- epm-release_upgrade: update-kernel -t std-def for p10
- epm-release_upgrade: restore sources list on errors

* Tue Aug 03 2021 Vitaly Lipatov <lav@altlinux.ru> 3.9.15-alt1
- epm-repack: drop tilda from deb version
- epm-release_upgrade: add support for p10

* Fri Jul 16 2021 Vitaly Lipatov <lav@altlinux.ru> 3.9.14-alt1
- repack: fix packing chrome-remote-desktop, hide it from epm play list (ALT bug 40492)

* Sun Jul 11 2021 Vitaly Lipatov <lav@altlinux.ru> 3.9.13-alt1
- epm play: add install chrome-remote-desktop
- epm-assure: fix the result code (ALT bug 40391)

* Sun Jul 04 2021 Vitaly Lipatov <lav@altlinux.ru> 3.9.12-alt1
- epm-restore: add skip unrelated requires
- release_upgrade: fix gdb removing
- repack: fix copying to the place (ALT bug 40347)
- prescription.d/zoom.sh: repack always (ALT bug 40367)
- prescription.d/telegram.sh: download stable version if latest has no binary (ALT bug 40368)
- epm-assure: return error from apt (ALT bug 40202)

* Thu Apr 22 2021 Vitaly Lipatov <lav@altlinux.ru> 3.9.11-alt1
- prescription.d/anydesk.sh: use latest version
- epm play: add Autodesk EAGLE install
- epm repack: add support for install any tarball, keep name and version
- epm play: add Telegram Desktop

* Tue Apr 20 2021 Vitaly Lipatov <lav@altlinux.ru> 3.9.10-alt1
- rewrite anydesk install to use RHEL8 build
- yandex-browser.sh: add instruction about libffmpeg.so install
- epm-repack: run repack.d/common.sh before repack.d/script.sh
- add repack.d/common.sh: move dist-packages to site-packages for python modules in /usr/lib

* Sat Apr 10 2021 Vitaly Lipatov <lav@altlinux.ru> 3.9.9-alt1
- repack.d/teamviewer.sh: drop /bin/ip require (see ALT bug 39891)
- prescription.d/brave.sh: fix downloading (ALT bug 39818)

* Mon Apr 05 2021 Vitaly Lipatov <lav@altlinux.ru> 3.9.8-alt1
- assistant.sh: upgrade to 4.2, preinstall fontconfig-disable-type1-font-for-assistant
- epm-print: fix constructname
- distr_info: fix c9f1 detection

* Tue Mar 30 2021 Vitaly Lipatov <lav@altlinux.ru> 3.9.7-alt1
- play code.sh: fix code download

* Tue Mar 30 2021 Vitaly Lipatov <lav@altlinux.ru> 3.9.6-alt1
- tools_eget: improve error handling
- fix spotify-client repack (ALT bug 39817)
- fix install zoom on ALTLinux i586
- epm-print constructname: fix bashism

* Sat Mar 27 2021 Vitaly Lipatov <lav@altlinux.ru> 3.9.5-alt1
- distr_info: add -z for print current CPU MHz
- epm-remove: fix remove skipping on failed deps

* Mon Mar 15 2021 Vitaly Lipatov <lav@altlinux.ru> 3.9.4-alt1
- glusterfs9: skip devel packages during upgrade
- repack.d/PacketTracer.sh: add repack for Cisco PacketTracer
- distr_info: fix package type detection for Kali Linux

* Tue Mar 09 2021 Vitaly Lipatov <lav@altlinux.ru> 3.9.3-alt1
- prescription.d/code.sh: fix for deb based system
- add repack.d/sbb.sh (Sberbank client)
- don't require rpm directly

* Thu Mar 04 2021 Vitaly Lipatov <lav@altlinux.ru> 3.9.2-alt1
- epm-sh-altlinux-contents-index: use rsync -z only for uncompressed files
- epm-restore: add nupkg restore support
- distro_info: fix --distro-arch for rpm based systems

* Wed Mar 03 2021 Vitaly Lipatov <lav@altlinux.ru> 3.9.1-alt1
- rewrite contents_index retrieving
- epm-sh-altlinux-contents-index: improve content_index list informativity

* Wed Mar 03 2021 Vitaly Lipatov <lav@altlinux.ru> 3.9.0-alt1
- epm: use rsync to get contents_index for ALT (with rsyncable gzip mirror)

* Thu Feb 25 2021 Vitaly Lipatov <lav@altlinux.ru> 3.8.9-alt1
- epm-play: fix duplicates in the installed list
- epm remove: don't try removing after rpm -e said there is not such package

* Sat Feb 20 2021 Vitaly Lipatov <lav@altlinux.ru> 3.8.8-alt1
- epm-repack: be verbose only with --verbose
- add repack.d for trueconf-server (unsupported!)
- fix some bashisms

* Tue Feb 16 2021 Vitaly Lipatov <lav@altlinux.ru> 3.8.7-alt1
- epm-play: allow mask unvaluable prescription, hide glibc-restore
- epm-play: disable check for already installed (it is allowed upgrade)
- repack.d/code.sh: drop firefox installing (closes: #39693)

* Tue Feb 16 2021 Vitaly Lipatov <lav@altlinux.ru> 3.8.6-alt1
- repack.d/code.sh: use upstream script to run code
- epm-play: fix save installed app
- teamviewer.sh: add comment about serv teamviewerd on
- add env EPM_OPTIONS support

* Tue Feb 02 2021 Vitaly Lipatov <lav@altlinux.ru> 3.8.5-alt1
- epm restore: add requirements/ dir support
- add glusterfs9 install
- prescription: add Visual Studio Code install
- prescription: fix error code for assisant and discord

* Thu Jan 21 2021 Vitaly Lipatov <lav@altlinux.ru> 3.8.4-alt1
- yum: add version support, disable sudo using
- prescripion.d/i586-wine*: fix removing (ALT bug 39320)
- set_sudo: if sudo required a password, end with fatal error
- epm-release_upgrade: add switch from prefdm to display-manager after upgrade (see altbug #26405)
- add brave-browser install: prescription.d/brave.sh

* Wed Jan 20 2021 Vitaly Lipatov <lav@altlinux.ru> 3.8.3-alt1
- add reception.d/yandex-disk.sh
- small fixes for yum command

* Wed Jan 20 2021 Vitaly Lipatov <lav@altlinux.ru> 3.8.2-alt1
- serv: fix help
- repack.d/anydesk.sh: preinstall needed packages
- epm: add --assumeyes alias for --auto
- add and pack yum command in eepm-yum subpackage
- repack.d/yandex-browser-beta.sh: add missed yandex-browser while repack rpm package (ALT bug 39564)
- repack.d/yandex-browser-beta.sh: install all requires packages before repacking
- repack.d/ICAClient.sh: filterout libc.so.6(GLIBC_PRIVATE) (ALT bug 39565)

* Wed Jan 06 2021 Vitaly Lipatov <lav@altlinux.ru> 3.8.1-alt1
- repack.d/tamtam-app.sh: set SUID for chromium-sandbox
- epm-download: force download before install if wildcard is used in URL

* Wed Jan 06 2021 Vitaly Lipatov <lav@altlinux.ru> 3.8.0-alt1
- move package manager detection to distr_info

* Wed Jan 06 2021 Vitaly Lipatov <lav@altlinux.ru> 3.7.6-alt1
- prescription/chromium-gost.sh: fix removing
- serv: use systemd by default for any system
- chromium-gost-stable.sh: drop obsoleted menu file
- epm play: add yandex-browser, improve repacking
- epm play: add spotify install support
- epm play: add tamtam messenger install support
- distr_info: use /etc/os-release firstly, drop obsoleted code
- distr_info: set rolling version for ArchLinux

* Sun Dec 20 2020 Vitaly Lipatov <lav@altlinux.ru> 3.7.5-alt1
- microsoft-edge-dev.sh: add fix for missed alternatives in rpm package
- repack: microsoft-edge-dev add /usr/bin/microsoft-edge in spec if missed
- add repack microsoft-edge.sh (for future)
- separate code for play command
- get_local_alt_contents_index: skip task lines from repolist (ALT bug 38766)
- epm-remove: make empty arg list is ok (ALT bug 39322)
- prescriptions for php7/php8: fix return status
- glusterfs7.sh: don't install glusterfs7-cli
- epm-assure: fix reenterability
- tools_eget: fix direct download from github
- epm-autoremove: disable interactive for all parts (ALT bug 39321)
- epm-autoorphans: add --auto support; print list for --dry-run
- i586-wine: return error on error

* Mon Dec 07 2020 Andrey Cherepanov <cas@altlinux.org> 3.7.4-alt1
- repack: add rule for ICAClient

* Mon Nov 23 2020 Vitaly Lipatov <lav@altlinux.ru> 3.7.3-alt1
- glibc-restore.sh: don't touch glibc package
- is_active_systemd: base on static info about systemd running
- epm-release_upgrade: run __check_system (assure we still have systemd) after upgrade
- add tip about epm repo --help and improve epm repo --help
- epm-repofix: add hack to fix apt-repo urls, some improvements

* Wed Nov 18 2020 Vitaly Lipatov <lav@altlinux.ru> 3.7.2-alt1
- improve anydesk repack
- epm-print: add epm print info command
- serv: add test command (for nginx -t, cupsd -t and so on)
- epm-restore: fix epm restore command example

* Wed Nov 11 2020 Vitaly Lipatov <lav@altlinux.ru> 3.7.1-alt1
- epm-release_upgrade: use [alt] sign for Sisyphus
- epm-autoremove: supports for python2 and python3 separately
- epm-sh-install: don't check vendor if a package is unaccesible
- add prescription python2-remove
- repack: add lightworks.sh

* Tue Nov 10 2020 Vitaly Lipatov <lav@altlinux.ru> 3.7.0-alt1
- drop alternative name upm, provide epm
- epm-restore: some improvements
- improve teamviewer repack

* Fri Nov 06 2020 Vitaly Lipatov <lav@altlinux.ru> 3.6.8-alt1
- epm-restore: add support for various names of requirements.txt file
- epm play: add anydesk, assistant, onlyoffice support
- various small improvements

* Mon Nov 02 2020 Vitaly Lipatov <lav@altlinux.ru> 3.6.7-alt1
- epm-install: return 0 if all packages are filtered out
- epm-addrepo: use sudocmd for apt-repo
- epm-repofix: disable root checking

* Sun Nov 01 2020 Vitaly Lipatov <lav@altlinux.ru> 3.6.6-alt1
- epm-restore: add requirements_dev.txt, setup.py, require.json (npm)
- epm-release_upgrade: drop signs if there are unknown vendor ID during update from repo

* Wed Oct 28 2020 Vitaly Lipatov <lav@altlinux.ru> 3.6.5-alt1
- repack skypeforlinux: drop unneeded /opt/skypeforlinux dir
- add play for discord
- eget: add hack for skip mask if there ?...= (some args)
- epm-epm_install: don't use epm command
- add prescription for i586-remove
- epm: print command when run with --verbose or EPM_VERBOSE is set
- epm-remove: add --simulate support for deb

* Tue Oct 27 2020 Vitaly Lipatov <lav@altlinux.ru> 3.6.4-alt1
- add repack for teams (move to /opt, fix reqs)
- play: add viber support
- repack: move skype to /opt, fix reqs
- improve all prescriptions for play

* Mon Oct 26 2020 Vitaly Lipatov <lav@altlinux.ru> 3.6.3-alt1
- epm-release-upgrade: remove gdb before update to p9
- tools_eget: update to eget 4.0 (wget/curl support)
- epm-sh-functions: always use internal tools_eget
- epm-epm_install: fix for install more short name

* Sat Oct 24 2020 Vitaly Lipatov <lav@altlinux.ru> 3.6.2-alt1
- prescriptions: use DISTRVERNDOR instead of distro_info
- prescriptions: add --remove support
- epm-prescription: add support for --list, --list-all, --remove

* Sat Oct 24 2020 Vitaly Lipatov <lav@altlinux.ru> 3.6.1-alt1
- use has_space from estrlist (works with dash)
- epm-repack: implement initial stoplist support for deb packages we don't want convert
- epm-repack: make fatal any errors in repack scripts
- add prescription for teamviewer

* Sat Oct 24 2020 Vitaly Lipatov <lav@altlinux.ru> 3.6.0-alt1
- epm-install: add --noscripts support for rpm install
- epm-install: disable scripts by default for outside vendors
- add prescription for teams, vivaldi
- add repack for vivaldi-stable
- prescription, repack: add PROGDIR to PATH
- distr_info: sync with distro_info-1.7

* Fri Oct 23 2020 Vitaly Lipatov <lav@altlinux.ru> 3.5.0-alt1
- epm-autoremove: add --auto support
- epm-repack: skip system dir packing
- add repack script for microsoft-edge-dev
- epm: introduce play command: use for install
       edge, zoom, chrome, chromium-gost, skype
       from the official sites

* Wed Oct 21 2020 Vitaly Lipatov <lav@altlinux.ru> 3.4.0-alt2
- add epm-repack subpackage (just a static requirements)

* Mon Oct 19 2020 Vitaly Lipatov <lav@altlinux.ru> 3.4.0-alt1
- serv-list_startup: temp. fix for non systemd systems
- serv: add list-failed command
- epm-repack: add workaround for empty Summary
- add repack support for dialog-ee-x deb package
- epm: disable warming up by default
- epm addrepo/removerepo: fix repo manipulating on deb systems
- epm-addrepo: initial implementation of addkey for deb

* Mon Oct 19 2020 Vitaly Lipatov <lav@altlinux.ru> 3.3.5-alt1
- epm-repo: fix set
- epm-release_upgrade: big rewrite, add support for downgrade to с8
- epm-release_upgrade: allow two params: from and to

* Fri Oct 16 2020 Vitaly Lipatov <lav@altlinux.ru> 3.3.4-alt1
- epm: skip all args with spaces (we don't support it)
- epm-dedup: add --direct support to use epm internal implementation
- epm-repofix: add support for yandex and basealt
- epm-addrepo: add support for basealt and yandex repo sites
- epm-release_upgrade: replace etersoft-gpgkeys with alt-gpgkeys if we have not LINUX@Etersoft repo
- epm-repo: add set command implemented via clean & change
- epm-repack: don't intersect with source rpm package

* Sun Oct 11 2020 Vitaly Lipatov <lav@altlinux.ru> 3.3.3-alt1
- fix typo in get_task_packages

* Sat Oct 10 2020 Vitaly Lipatov <lav@altlinux.ru> 3.3.2-alt1
- mask direct in assure_exists
- epm-repofix: mask apt-repo using
- update tools_estrlist from estrlist package
- epm-remove: add --skip-missed

* Wed Oct 07 2020 Vitaly Lipatov <lav@altlinux.ru> 3.3.1-alt1
- get_task_packages: add arepo packages (i586) too
- epm-upgrade: drop devel subpackages from upgrade from a task
- update tools_estrlist from estrlist package
- update glibc-restore prescription

* Tue Oct 06 2020 Vitaly Lipatov <lav@altlinux.ru> 3.3.0-alt1
- add epm prescription support
- add prescription for install missed i586 packages (i586-fix)
- add prescriptions for wine, php7, glusterfs7, glusterfs8
- distr_info: sync with distro_info-1.3

* Wed Sep 30 2020 Vitaly Lipatov <lav@altlinux.ru> 3.2.6-alt1
- autoremove: use apt-get autoremove on ALT by default
- epm-mark: add apt-mark support for ALT and deb based systems
- epm-repack: add workaround for spaced paths to pkg
- add PackageKit commands
- zoom.sh: s/return/exit (ALT bug 39014)

* Mon Aug 24 2020 Vitaly Lipatov <lav@altlinux.ru> 3.2.5-alt1
- epm-repack: always use anypackage to rpm function for deb->rpm conversion
- epm-repack: drop dir "/" and other root dir paths from a file list
- epm-repack: improve cleanup tmp dir
- add repack scripts for InfoWatch products

* Fri Jul 24 2020 Andrey Cherepanov <cas@altlinux.org> 3.2.4-alt1
- fix repack rules for mssql-server: remove libcrypto-devel and fix path to sysctl

* Sat Jul 04 2020 Vitaly Lipatov <lav@altlinux.ru> 3.2.3-alt1
- epm-download: force download remote package on ALTtoo
- epm-assure: don't use direct epm call to package install
- epm-upgrade: add missed task number arg
- epm-sh-functions: disable broken eget output
- epm-Install: ignore failed update by force param

* Mon Jun 22 2020 Vitaly Lipatov <lav@altlinux.ru> 3.2.2-alt1
- filelist: fix grep by contents

* Mon May 18 2020 Vitaly Lipatov <lav@altlinux.ru> 3.2.1-alt1
- epm query_file: return error if file is missed
- add zoom repack rule

* Mon Mar 09 2020 Vitaly Lipatov <lav@altlinux.ru> 3.2.0-alt1
- epm: use packagekit name for PackageKit
- serv: add /etc/eepm/serv.conf support
- addrepo/removerepo: add dry-run support
- use dnf by default on Fedora based system
- epm: improve help
- implement epm repo [list|add|remove|fix]
- implement serv cat
- add epm repo clean|save|restore (just skeleton)

* Wed Feb 19 2020 Vitaly Lipatov <lav@altlinux.ru> 3.1.7-alt1
- epm repofix: replace sources.list only on ALT
- serv log: run without follow (-f) by default
- epm addrepo: fix add url
- epm-repofix: add initial support for repofix etersoft
- epm repofix: unified subst rules (fix for p9)

* Sun Feb 16 2020 Vitaly Lipatov <lav@altlinux.ru> 3.1.6-alt1
- removerepo: fix tasks remove
- rewrite removerepo
- epm remove: fix remove status

* Wed Feb 12 2020 Vitaly Lipatov <lav@altlinux.ru> 3.1.5-alt1
- epm-install: fix double run rpm installing on ALT
- epm-remove: don't use hilevel command if --nodeps
- epm-remove: change to a writable dir (/tmp) before remove
- epm-restore: temp. implementation of python requires translation to spec

* Wed Feb 05 2020 Vitaly Lipatov <lav@altlinux.ru> 3.1.4-alt1
- epm-repack: alien will use rpmbuild, assure we have it
- epm-repack: repack only selected packages with abs paths (eterbug #14411)
- epm: increase stdinput wait to 10 seconds
- epm-print: improve print pkgsourcename

* Fri Jan 31 2020 Vitaly Lipatov <lav@altlinux.ru> 3.1.3-alt1
- commit packed files
- distro_info related fixes
- add initial openrc support
- add restore command (install packages by project list (python's requirements.txt)
- epm install: forbid src.rpm installation
- epm repolist: support task number(s)
- epm repack: more cleanup output, print list of converted packages
- epm restore: add using ldd-requires for binary files

* Tue Nov 26 2019 Vitaly Lipatov <lav@altlinux.ru> 3.1.2-alt1
- improve homebrew support
- serv: add edit support for systemd
- fixes for ALT p9 detection
- epm query_file: use -- after options
- use external distro_info on non ALT systems
- epm: add support for a few tasks in addrepo/removerepo/install
- upgrade: add support for epm upgrade TASK (upgrade only already installed packages)
- remove TASK: remove all packages from the TASK
- release_upgrade: install alt-gpgkeys firstly

* Tue Nov 12 2019 Vitaly Lipatov <lav@altlinux.ru> 3.1.1-alt1
- epm-dedup: fix info message (ALT bug 37473)
- epm: add --no-stdin support (do not read commands from stdin)
- run internal eepm with --inscript (no read from stdin) (ALT bug 37209)

* Fri Nov 08 2019 Vitaly Lipatov <lav@altlinux.ru> 3.1.0-alt1
- add epm full-upgrade
- kernel update/remove: add --auto support (non interactive)
- is_active_systemd: rewrite systemd detection
- serv: add print out virtualization type (via systemd helper)

* Tue Nov 05 2019 Vitaly Lipatov <lav@altlinux.ru> 3.0.0-alt1
- distr_info: p9 support
- addrepo: add check for empty DISTRVERSION
- epm install: add support for several task numbers
- fix tasknumber checking
- addrepo: add support for dnf, add support for epel repo add
- release_upgrade: install etersoft-gpgkeys firstly if used one
- epm: add alias for policy (resolve) and release-upgrade (upgrade-system)
- add initial packagekit (pkcon) support
- more clean and strict rules
- workaround against ALT bug 37272

* Sat Sep 28 2019 Vitaly Lipatov <lav@altlinux.ru> 2.6.0-alt1
- add repack.d/XenDesktopVDA.sh (ALT bug 37167)
- fix systemd detection
- epm-check_updated_repo: fix wrong cleaned variable
- serv-log: add sshd support
- repack mssql-server.sh: improve requires

* Thu Aug 15 2019 Vitaly Lipatov <lav@altlinux.ru> 2.5.10-alt1
- move dedup code to the separate command
- epm dedup: add apt-get dedup from apt-get dedup support
- epm search: improve for zypper
- release_upgrade: rewrite to p9 upgrade support

* Fri May 17 2019 Vitaly Lipatov <lav@altlinux.ru> 2.5.9-alt1
- epm-check: use rpmevrcmp to delete old versions
- epm-sh-functions: improve systemd detection (docker support)
- support release upgrade for p9

* Tue Mar 26 2019 Vitaly Lipatov <lav@altlinux.ru> 2.5.8-alt1
- add trueconf-client repack config
- epm: set timeout for 2 secs
- fix broken pkg_filenames

* Mon Feb 25 2019 Vitaly Lipatov <lav@altlinux.ru> 2.5.7-alt1
- epm downgrade: add --auto support
- add CONFIGDIR support
- add repack scripts for chromium-gost and google-chrome
- fix comments

* Tue Feb 05 2019 Vitaly Lipatov <lav@altlinux.ru> 2.5.6-alt1
- check: improve remove dupls: remove identical packages, add common removing

* Fri Jan 25 2019 Vitaly Lipatov <lav@altlinux.ru> 2.5.5-alt1
- check: add fix duplicates
- epm: keep sssd-ad during upgrade

* Thu Nov 29 2018 Vitaly Lipatov <lav@altlinux.ru> 2.5.4-alt1
- add Amzn (Amazon Linux AMI) support
- rename README to README.md
- fix openSUSE Leap support
- epm-release_upgrade: force install make-initrd if exists when upgrade to Sisyphus

* Sat Oct 06 2018 Vitaly Lipatov <lav@altlinux.ru> 2.5.3-alt1
- distr_info -b: add 64 bit for aarch64
- epm-print: fix release output, add version-release support
- add yandex-browser-beta.sh
- add --short support for what-depends

* Tue Jul 24 2018 Vitaly Lipatov <lav@altlinux.ru> 2.5.2-alt1
- distr_info: add OpenWrt detection
- distr_info: drop obsoleted systems
- fix inputistty (implement via test -t)
- distr_info: use awk instead tr (broken in busybox on OpenWrt), cleanup code

* Tue Jul 17 2018 Vitaly Lipatov <lav@altlinux.ru> 2.5.1-alt1
- distr_info: small fixes
- epm-query: fix __print_suffix (skip for empty arg)

* Wed Jul 04 2018 Vitaly Lipatov <lav@altlinux.ru> 2.5.0-alt1
- epm autoremove: skip manually installed packages on ALT

* Mon Jun 18 2018 Vitaly Lipatov <lav@altlinux.ru> 2.4.9-alt1
- repack: run independently to user's .rpmmacros

* Thu Jun 07 2018 Vitaly Lipatov <lav@altlinux.ru> 2.4.8-alt1
- autoorphans: assure for package-cleanup for yum/dnf
- apt-dpkg: implement addrepo/removerepo
- addrepo: add ALT branch support
- distr_info: support ALT starter kits
- epm-packages: add arch on deb

* Mon Mar 19 2018 Vitaly Lipatov <lav@altlinux.ru> 2.4.7-alt1
- checkpkg: detect rpm --nosignature/--nogpg
- epm-query: fix check only names without arch

* Mon Feb 26 2018 Vitaly Lipatov <lav@altlinux.ru> 2.4.6-alt1
- distr_info: cleanup code, fix quotes
- checkpkg: check only md5 (skip gpg)
- implement repack for rpm to deb and deb to rpm conversion

* Sun Feb 04 2018 Vitaly Lipatov <lav@altlinux.ru> 2.4.5-alt1
- implement assure_distr and use it
- add repack command and move all repack code to a separate module

* Fri Dec 22 2017 Vitaly Lipatov <lav@altlinux.ru> 2.4.4-alt1
- distr_info: check if proc exists before use
- repack: add duplicati support

* Thu Dec 14 2017 Vitaly Lipatov <lav@altlinux.ru> 2.4.3-alt1
- implement __epm_search_internal
- full search output for Slackware only with --verbose
- fix simulate for Slackware

* Tue Dec 12 2017 Vitaly Lipatov <lav@altlinux.ru> 2.4.2-alt1
- epm-install: fix --skip-install with dnf/yum
- dnf/yum: fix install/remove current arch packages (https://bugzilla.redhat.com/show_bug.cgi?id=1525164)

* Tue Dec 12 2017 Vitaly Lipatov <lav@altlinux.ru> 2.4.1-alt1
- add teamviewer.sh for repack (ALT bug 34318)

* Sun Dec 10 2017 Vitaly Lipatov <lav@altlinux.ru> 2.4.0-alt1
- epm: add /etc/eepm/eepm.conf support
- epm install: add --repack support (binary rpm repacking before install)
- add --scripts support to repack foreign packages with alien
- epm-install: add /etc/eepm/repack.d/PKGNAME.sh support during repacking
- add mssql-server, skypeforlinux rules
- revert "epm whatdepends: use rdepends": miss many dependencies

* Sat Dec 09 2017 Vitaly Lipatov <lav@altlinux.ru> 2.3.6-alt1
- drop arch suffix adding (we can't distinct between arch/noarch)
- improve --skip-installed on x86_64 Fedora based: check for noarch too

* Thu Dec 07 2017 Vitaly Lipatov <lav@altlinux.ru> 2.3.5-alt1
- serv-status: mask stderr in is_service_running
- epm-query: fix list package by package
- serv list-all: cleanup output
- serv list: improve speed with run sudo once
- serv status: improve running state detection
- query: replace (x86-32) with .i686 for rpm/dnf

* Wed Dec 06 2017 Vitaly Lipatov <lav@altlinux.ru> 2.3.4-alt1
- apply prefix only if there are no other prefix

* Tue Dec 05 2017 Vitaly Lipatov <lav@altlinux.ru> 2.3.3-alt1
- add repo alias for repolist
- epm-install: add options support during cross install
- distr_info: distinct between x86 and x86_64 for -a
- epm install: expand package names with arch before isinstalled checking (eterbug #12332)

* Fri Dec 01 2017 Vitaly Lipatov <lav@altlinux.ru> 2.3.2-alt1
- fix --auto remove for dnf
- release_upgrade: do not update rpm apt when downgraded from Sisyphus
- release_upgrade: fix downgrade to p8
- release_upgrade: ask confirm before upgrade
- epm: add --non-interactive alias for --auto

* Sun Nov 19 2017 Vitaly Lipatov <lav@altlinux.ru> 2.3.1-alt1
- epm whatdepends: use rdepends
- repofix: fix signing when we have /
- query_file: only inform about epm sf using
- allow ei/ik install any package(s) from Korinf
- ei/ik: add support for --list [mask], install via eget

* Sun Nov 12 2017 Vitaly Lipatov <lav@altlinux.ru> 2.3.0-alt2
- epm: rewrite release_upgrade for ALT
- autoremove: small improvement
- remove: add support dry mode for rpm/apt

* Sat Nov 11 2017 Vitaly Lipatov <lav@altlinux.ru> 2.2.0-alt1
- use external eget on ALT
- disable one file version packing
- update internal eget to 2.0

* Fri Nov 10 2017 Vitaly Lipatov <lav@altlinux.ru> 2.1.10-alt1
- install: print low level install command if args is empty
- epm: add wd alias for whatdepends
- epm-clean: add --noconfirm for pacman
- fix and text install via url with wildcard

* Wed Nov 08 2017 Vitaly Lipatov <lav@altlinux.ru> 2.1.9-alt1
- tasknumber: fix bashism

* Thu Nov 02 2017 Vitaly Lipatov <lav@altlinux.ru> 2.1.8-alt1
- epm addrepo: use http for ALT archive, add date format checking
- ep-seach: use ~ for negate and ^ for a begin of line in __epm_search_make_grep

* Mon Oct 23 2017 Vitaly Lipatov <lav@altlinux.ru> 2.1.7-alt1
- improve addrepo (add archive DATE support) and removerepo (archive, tasks)

* Sun Oct 22 2017 Vitaly Lipatov <lav@altlinux.ru> 2.1.6-alt1
- add support for ALT girar task number to install/remove, improve addrepo/removerepo
- distr_info: add support for get info about arch, bus size, memory size, base os name
- add warmup bases support and use it

* Wed Oct 18 2017 Vitaly Lipatov <lav@altlinux.ru> 2.1.5-alt1
- distr_info: add firstupper function, implement full /etc/os-release checking
- add --dry-run support to remove, autoorphans, autoremove
- autoremove: add support for autoremove [libs|python|perl|libs-devel]

* Mon Oct 16 2017 Vitaly Lipatov <lav@altlinux.ru> 2.1.4-alt1
- add skip # in task number
- add support for just task number in removerepo
- repofix: add sign for Etersoft Sisyphus

* Thu Sep 14 2017 Vitaly Lipatov <lav@altlinux.ru> 2.1.3-alt1
- use force package selection only in non interactive install
- kernel_update: add update repo if needed
- install/upgrade: add debug output for apt when --verbose

* Fri Aug 04 2017 Vitaly Lipatov <lav@altlinux.ru> 2.1.2-alt1
- apt install: add force package selection (see ALT bug #22572)

* Mon Jul 31 2017 Vitaly Lipatov <lav@altlinux.ru> 2.1.1-alt1
- distr_info: fix tr using
- install --show-command-only supports hi level names now

* Sat Jul 22 2017 Vitaly Lipatov <lav@altlinux.ru> 2.1.0-alt1
- fix quotes (eterbug #11863)
- make shellcheck happy
- check_code.sh: skip global vars

* Fri Jul 21 2017 Vitaly Lipatov <lav@altlinux.ru> 2.0.9-alt1
- epm-filelist: add support with yum and dnf
- imlrement check for dnf via dnf check
- add support for ALT Linux t7

* Thu Jun 15 2017 Vitaly Lipatov <lav@altlinux.ru> 2.0.8-alt1
- make shellcheck more happy
- improve epm query
- epm-search-file: force overwrite list file
- epm-info: add support for local rpm and deb files

* Wed Apr 05 2017 Vitaly Lipatov <lav@altlinux.ru> 2.0.7-alt1
- serv-status: use -l for systemd status
- emp-query: improve for pacman
- epm-query: fix is_installed

* Mon Mar 13 2017 Vitaly Lipatov <lav@altlinux.ru> 2.0.6-alt1
- epm-packages: improve sort output
- hack to support old lz4

* Fri Mar 10 2017 Vitaly Lipatov <lav@altlinux.ru> 2.0.5-alt1
- epm sf: make compressed cache for local file too
- rewrite epm sf, colorify it
- more correct message when empty run

* Thu Mar 09 2017 Vitaly Lipatov <lav@altlinux.ru> 2.0.4-alt1
- epm-policy: move to hilevel package name
- implement local cache for contents index for ALT repos

* Tue Mar 07 2017 Vitaly Lipatov <lav@altlinux.ru> 2.0.3-alt1
- fix query hilevel name for yum/dnf
- epm install: fix install rpm on deb
- add missed in some cases AstraLinux and GosLinux

* Thu Mar 02 2017 Vitaly Lipatov <lav@altlinux.ru> 2.0.2-alt1
- distr_info: fix version detection for all ALT p8 distros
- add workaround for ALT rpm missed https support
- install librpm7 during upgrade to Sisyphus
- improve systemd checking

* Tue Feb 07 2017 Vitaly Lipatov <lav@altlinux.ru> 2.0.1-alt1
- autoremove: skip -32bit suffix

* Mon Jan 16 2017 Vitaly Lipatov <lav@altlinux.ru> 2.0.0-alt1
- distr_info: fix get lsb-release file with quoted fields
- epm-download: add filename empty checking
- epm info: add URL support
- epm upgrade: allow extra args
- release_upgrade: improve for Fedora
- epm-download: add support for urpm
- check_update_repo: check for /var/lib/apt/lists date
- query_file: improve check for relative path
- epm-automove: fix i586-lib issue
- fix systemd detection
- epm: add/remove autoimports

* Wed Dec 07 2016 Vitaly Lipatov <lav@altlinux.ru> 1.9.9-alt1
- add own realpath implementation if missed
- add openSUSE Tumbleweed support
- autoremove: do separate removing cycles for python/perl and libs
- epm-site: fix json parsing
- epm-download: realize download via info from packages.altlinux.org
- epm-install: add direct install (not via apt) support for ALT Linux
- addrepo: implement support for epm addrepo etersoft

* Thu Dec 01 2016 Vitaly Lipatov <lav@altlinux.ru> 1.9.8-alt1
- epm-install: move download code to epm-download
- epm-checkpkg: add support for checking package by url
- downgrade: use distro-sync for downgrade with yum/dnf
- autoorphans/autoremove: fix uses package-cleanup with yum/dnf
- epmqf: use realpath for exists files by default
- improve systemd detection

* Tue Nov 15 2016 Vitaly Lipatov <lav@altlinux.ru> 1.9.7-alt1
- fix build install
- small fixes

* Sun Oct 02 2016 Vitaly Lipatov <lav@altlinux.ru> 1.9.6-alt1
- epm: improve message about incorrect command
- workaround for sudo -h prints first line in stderr
- example support for service SERVICE log command

* Fri Sep 23 2016 Vitaly Lipatov <lav@altlinux.ru> 1.9.5-alt1
- fix systemd detection
- initial log command support
- fix anyservice list (need anyservice 0.5 or above)

* Fri Sep 23 2016 Vitaly Lipatov <lav@altlinux.ru> 1.9.4-alt1
- distr_info: fix checking on MacOS
- brew fixes
- autoremove: enable deep remove by default
- small fixes

* Wed Aug 24 2016 Vitaly Lipatov <lav@altlinux.ru> 1.9.3-alt1
- implement cross install for rpm and deb packages
- serv: add runit support (Void Linux)
- serv-reload: add fallback via restart
- serv-try_restart: add fallback via restart
- small fixes

* Tue Aug 23 2016 Vitaly Lipatov <lav@altlinux.ru> 1.9.2-alt1
- add Void Linux initial support
- addrepo/removerepo: fix used repo id string
- release-upgrade: fix direct apt-repo
- epm install: disable optimize when install foreign packages
- serv: more verbose
- rewrite query and packages

* Thu Aug 18 2016 Vitaly Lipatov <lav@altlinux.ru> 1.9.1-alt1
- upgrade: add --auto support for apt and yum/dnf
- serv: add reload command support
- improve eget to support -O file
- epm-install: add real support install by url
- epm_install: rewrite, use direct install via epm_install
- epm_install: rewrite with pkg_urls support using

* Wed Aug 17 2016 Vitaly Lipatov <lav@altlinux.ru> 1.9.0-alt1
- improve urpmi support
- serv: check anyservice support against anyservice version 0.3
- autoremove: ignore libvirt

* Mon Aug 15 2016 Vitaly Lipatov <lav@altlinux.ru> 1.8.8-alt1
- epm-install: skip low-level when install by path
- anyservice support fixes
- serv: some anyssh fixes

* Sun Aug 14 2016 Vitaly Lipatov <lav@altlinux.ru> 1.8.7-alt1
- realize autoorphans/autoremove for zypper >= 1.9.2 in SUSE
- introduce epm remove-old-kernels command
- epm clean: clean local repo cache only with --force
- serv: add anyservice support
- small fixes

* Tue Jul 19 2016 Vitaly Lipatov <lav@altlinux.ru> 1.8.6-alt1
- epm-sh-functions: fix sudo -- detection
- distr_info: add AstraLinux support
- epm-sh: add AstraLinux and Elbrus support
- add epmrl alias for epm rl
- epm-autoremove: add nvidia-clean-driver
- epm-autoremove: use ALTLinux case instead apt-rpm

* Sat Jun 25 2016 Vitaly Lipatov <lav@altlinux.ru> 1.8.5-alt1
- add Tiny Core Linux support (tcl, tce)
- improve dnf support: add release-upgrade
- improve ALT Linux release upgrade

* Mon May 30 2016 Vitaly Lipatov <lav@altlinux.ru> 1.8.4-alt1
- epm install: add initial support for cross install packages (deb/rpm packages on rpm/deb-based hosts)
- install: add --noremove support for apt
- repofix: add check for vendor key if set it
- add check if sudo supports --
- repofix: skip useless Sisyphus replacements
- release_upgrade: skip confirm if there are no changes
- epm-query: add semihack for check removed packages
- epm: add support for run script from stdin

* Mon May 23 2016 Vitaly Lipatov <lav@altlinux.ru> 1.8.3-alt1
- autoorphans: do real removing
- autoremove: add update-kernel version 0.9.9 checking
- autoorphans/autoremove: improve excludes

* Fri May 20 2016 Vitaly Lipatov <lav@altlinux.ru> 1.8.2-alt1
- epm_install: added command for install or update eepm package from all in one script
- add --no-remove support during upgrade
- epm-download: add yumdownloader support
- epm-autoorphans: realize print list
- epm-autoremove: realize with apt-cache list-nodeps from apt-scripts
- epm-assure: fix for existing path checking
- distr_info: drop subversion from Debian distro version

* Thu Apr 28 2016 Vitaly Lipatov <lav@altlinux.ru> 1.8.1-alt1
- release-upgrade: install altlinux-release-p? only if /etc/altlinux-release belongs to sisyphus

* Wed Apr 27 2016 Vitaly Lipatov <lav@altlinux.ru> 1.8.0-alt1
- commit packed files
- repofix: replace Etersoft branches only if have Etersoft key
- release_upgrade: install update-manager-core package for deb-based

* Sun Apr 24 2016 Vitaly Lipatov <lav@altlinux.ru> 1.7.6-alt1
- fix assure_exists
- epm-assure: improve version checking

* Sun Apr 24 2016 Vitaly Lipatov <lav@altlinux.ru> 1.7.5-alt1
- epm-print: add compare version command
- repofix: fix Sisyphus replace
- release_upgrade: do packages downgrade after changes to p8 from Sisyphus
- epm-assure: rewrite to realize correct version comparing
- kernel_update: run remove-old-kernels too

* Sat Apr 23 2016 Vitaly Lipatov <lav@altlinux.ru> 1.7.4-alt1
- release-upgrade: small logic improvements

* Sat Apr 23 2016 Vitaly Lipatov <lav@altlinux.ru> 1.7.3-alt1
- epm release-upgrade: check for glibc-core-2.17
- release-upgrade: add detect current system by apt repo
- release-upgrade: rewrite to support p8 -> Sisyphus and vice versa

* Wed Apr 20 2016 Vitaly Lipatov <lav@altlinux.ru> 1.7.2-alt1
- distr_info: fix os-release detection

* Wed Apr 20 2016 Vitaly Lipatov <lav@altlinux.ru> 1.7.1-alt1
- epm: added alpine apk package manager install, update, remove, qa, search commands
- fix Simply Linux 6.0 detection
- kernel_update: do not install kernel if it is not installed (for ovz containers)

* Tue Apr 19 2016 Vitaly Lipatov <lav@altlinux.ru> 1.7.0-alt1
- epm release-upgrade with ALT Linux p8 support
- epm-reinstall: add names filtering (to support epmqp some | epm reinstall)
- release-upgrade: print some info

* Tue Apr 19 2016 Vitaly Lipatov <lav@altlinux.ru> 1.6.9-alt1
- check if systemd is active
- release_upgrade: fix version

* Mon Apr 18 2016 Vitaly Lipatov <lav@altlinux.ru> 1.6.8-alt1
- small output fix
- rewrite release-upgrade

* Fri Apr 15 2016 Vitaly Lipatov <lav@altlinux.ru> 1.6.7-alt1
- release_upgrade: fix sign replacement
- fix epm_update
- set p8 sign and install apt-conf-branch
- repofix: add signs for ALT Linux or Etersoft branches

* Fri Apr 15 2016 Vitaly Lipatov <lav@altlinux.ru> 1.6.6-alt1
- release_upgrade: improve upgrade way
- epm: update copyright date

* Fri Apr 15 2016 Vitaly Lipatov <lav@altlinux.ru> 1.6.5-alt1
- restrict sudo args
- small fixes

* Fri Apr 15 2016 Vitaly Lipatov <lav@altlinux.ru> 1.6.4-alt1
- epm-repofix: use sed -r instead perl -pi
- pack_in_onefile: fix run positional load_helper
- initial support for upgrade ALT Linux release to p7 / p8
- fix repofix code

* Tue Apr 05 2016 Vitaly Lipatov <lav@altlinux.ru> 1.6.3-alt1
- epm-checksystem: add assure_exists time
- check_updated_repo fix epm update

* Thu Mar 17 2016 Vitaly Lipatov <lav@altlinux.ru> 1.6.2-alt2
- add check_reqs script and cleanup all reqs

* Thu Mar 17 2016 Vitaly Lipatov <lav@altlinux.ru> 1.6.2-alt1
- epm: print error for extra unallowed args
- drop time requires

* Fri Feb 26 2016 Vitaly Lipatov <lav@altlinux.ru> 1.6.1-alt1
- distr_info: add Simply Linux detection
- epm: use yum-config-manager for managing repo in yum based distros
- fix downgrade for LINUX@Etersoft, Debian, Ubuntu, add support for downgrade one or a few packages
- epm search: optimize grep when search for one word, apply short option before all, disable localized description
- epm-site: use https for packages.altlinux.org
- add serv print command
- serv: fix systemd detection

* Wed Jan 27 2016 Vitaly Lipatov <lav@altlinux.ru> 1.6.0-alt1
- release long term support version 1.6
- epm-print: add print specname
- rewrite eget

* Wed Dec 16 2015 Vitaly Lipatov <lav@altlinux.ru> 1.5.25-alt1
- epm-checksystem: fix working in packed
- fix packed version
- improve dnf support
- small fixes

* Tue Dec 01 2015 Vitaly Lipatov <lav@altlinux.ru> 1.5.24-alt1
- add support apt-cyg on Cygwin
- drop pks-db requires
- epm-check_updated_rep: do not check on deb systems
- epm-query: fix print package version for other systems

* Sun Nov 22 2015 Vitaly Lipatov <lav@altlinux.ru> 1.5.23-alt1
- epm install: disable update if try install local package files
- epm clean: remove partial files
- real check if package(s) is installed
- small improve print name

* Sun Oct 25 2015 Vitaly Lipatov <lav@altlinux.ru> 1.5.22-alt1
- distr_info: fix ALT Linux version detection
- epm: fix print help command
- fix epm repofix
- improve epm-filelist
- use short names when possible

* Tue Oct 13 2015 Vitaly Lipatov <lav@altlinux.ru> 1.5.21-alt1
- introduce epm print for print out package names and fields
- epm-site: use functions from epm-print
- epm-remove: do short package name from deb

* Mon Oct 12 2015 Vitaly Lipatov <lav@altlinux.ru> 1.5.20-alt1
- distr_info: add mcst support
- skip update checking for non root users have no nopassword sudo
- epm_checksystem: add initial file for check system health

* Wed Aug 26 2015 Vitaly Lipatov <lav@altlinux.ru> 1.5.19-alt1
- epm-clean: add deb-based support
- check_updated_repo: use $SUDO for check if updated
- epm-site: get url for noninstalled packages from packages.altlinux.org on ALT Linux

* Tue Aug 25 2015 Vitaly Lipatov <lav@altlinux.ru> 1.5.18-alt1
- epm: add policy (like apt-cache policy) command
- initial repofix code, need fix regexp and test
- epm-filelist: realize low level file list for rpm in the same code
- fix checking update files
- epm clean: clean all cached files on ALT

* Wed Aug 19 2015 Vitaly Lipatov <lav@altlinux.ru> 1.5.17-alt1
- fix update repo checking
- print Uwaga about eatmydata only if verbose mode
- changelog: use query rpm mode for --changelog

* Sun Aug 16 2015 Vitaly Lipatov <lav@altlinux.ru> 1.5.16-alt1
- run update if repo info older than 1 day
- epm-query_file: fix read link
- add epm url|site command (with -p arg for open at packages.altlinux.org)

* Wed Aug 12 2015 Vitaly Lipatov <lav@altlinux.ru> 1.5.15-alt1
- epm-assure: fix for dir checking support
- epm query file: fix recursion result and more quoting

* Fri Jul 24 2015 Vitaly Lipatov <lav@altlinux.ru> 1.5.14-alt1
- simulate: allow Exiting on user Command in any place of the line

* Tue Jul 21 2015 Vitaly Lipatov <lav@altlinux.ru> 1.5.13-alt1
- epm-assure: add support for checking any path on a file system
- small fixes

* Fri Jul 10 2015 Vitaly Lipatov <lav@altlinux.ru> 1.5.12-alt1
- epm: initial download package support
- fix update and simulate for dnf
- allow changelog and query file for dnf
- install: allow return command for dnf
- use dnf only if /var/lib/dnf/yumdb is exists

* Thu Jul 09 2015 Vitaly Lipatov <lav@altlinux.ru> 1.5.11-alt1
- epm-filelist: add support file list for noninstalled packages on deb
- introduce autoorphans command
- epm-install: add workaround to fix urls works
- fix behaviour when has dir with the same name like package
- serv: implement native restart
- use dnf on Fedora if exists

* Wed Feb 25 2015 Vitaly Lipatov <lav@altlinux.ru> 1.5.10-alt1
- serv-status: realize detection scheduled status for Ubuntu
- epm-sh: fix withtimeout

* Sat Feb 21 2015 Vitaly Lipatov <lav@altlinux.ru> 1.5.9-alt1
- fix withtimeout (was incorrect workaround)
- remove epm-eget -> tools-eget for exclude from one pack file
- add epmI == epm Install
- serv-enable: use chkconfig --add and chkconfig SERVICE on
- query_file: fix for dirs

* Wed Dec 24 2014 Vitaly Lipatov <lav@altlinux.ru> 1.5.8-alt1
- add initial snappy support
- remove extra deps

* Fri Dec 05 2014 Vitaly Lipatov <lav@altlinux.ru> 1.5.7-alt1
- checkpkg: add msi checking
- epm-packages: fix --sort
- serv-enable: assure chkconfig add
- autoremove: do not remove libnss-*, *debuginfo
- fatal exit if assure_exists is failed
- epm: fix search file in ALT Linux repo
- epm: add 'epm s' like epms
- initial eget commit

* Thu Jul 17 2014 Vitaly Lipatov <lav@altlinux.ru> 1.5.6-alt1
- assure we have a command rpm/dpkg when work with a package file
- fix for use package name list in quotes
- fix build without rpm-build-altlinux-compat

* Sat Jun 07 2014 Vitaly Lipatov <lav@altlinux.ru> 1.5.5-alt1
- fix epmqp, epm clean for FreeBSD
- epm programs: use /usr/local/share/applications on BSD systems
- epm reinstall: add pkgng support
- fix timeout using on FreeBSD

* Wed Jun 04 2014 Vitaly Lipatov <lav@altlinux.ru> 1.5.4-alt1
- add initial support for FreeBSD's pkgng
- add audit command for check installed packages against known vulnerabilities

* Wed May 28 2014 Vitaly Lipatov <lav@altlinux.ru> 1.5.3-alt1
- prefer to use init script directly
- introduce downgrade command
- use correct datadir

* Tue Mar 25 2014 Vitaly Lipatov <lav@altlinux.ru> 1.5.2-alt1
- use repolist for get local repo path
- support --auto for reinstall
- epm-requires: fix typo

* Wed Mar 05 2014 Vitaly Lipatov <lav@altlinux.ru> 1.5.1-alt1
- epm: check real file detection
- checkpkg: use assure for erc
- simulate: add missed --dry-run for zypper
- epm-check_updated: fix if perms is unsufficient

* Wed Feb 26 2014 Vitaly Lipatov <lav@altlinux.ru> 1.5.0-alt1
- distr_info: add Android detection
- add initial android support
- epm: use eatmydata on kernel update
- workaround for infinity wait in cat
- add aptitude support
- get repo info for first time
- add epm assure for check if command is exists
- epm: fix commands, helps, eatmydata using

* Tue Jan 28 2014 Vitaly Lipatov <lav@altlinux.ru> 1.4.6-alt1
- drop apt/rpm requires for non ALT distro
- epm-query_file: do search_file with full path if exists
- print about eatmydata only for u/i/r
- epm-search: add support --short option
- epm-search: remove unsupported --

* Tue Oct 29 2013 Vitaly Lipatov <lav@altlinux.ru> 1.4.5-alt1
- epm: check for -- after options
- fix bashisms
- epm provides/requires: fix for rpm files
- separate check input and output
- epm-filelist: add less
- realize autoremove orphaned packages (unused libs*)

* Tue Oct 22 2013 Vitaly Lipatov <lav@altlinux.ru> 1.4.4-alt1
- epm: get package names from stdin if it is pipe
- fix stderr issues

* Mon Oct 21 2013 Vitaly Lipatov <lav@altlinux.ru> 1.4.3-alt1
- rewrite code without bashisms
- search colorifer: fix colorifing all args
- epm: use eatmydata if installed (set EPMNOEATMYDATA for skip)
- add initial support for epm conflicts
- whatdepends/whatprovides: all use exists files as goals
- add epmsf as link to epm sf command
- epm: normalize options
- epmql (epm-filelist): add support for list files of the remote packages

* Tue Oct 08 2013 Vitaly Lipatov <lav@altlinux.ru> 1.4.2-alt1
- add initial support for guix
- rewrite epm_requires and epm_provides
- remove mandatory requires to apt-repo
- fix epm query on Gentoo (disable colorifing for grep)
- epm-query: support for short form of package name on Gentoo
- epm-query: realize is_installed via internal function (for pkg names only), speed optimize
- improve MacOS support
- epm-query: fix for query non installed packages
- epm-filelist: allow list of foreign packages
- introduce get_package_type and use it
- epm-remove: do not use --purge on apt-rpm
- epm-changelog: add support for noninstalled packages on ALT
- install: do non interactive really non interactive

* Thu Sep 05 2013 Vitaly Lipatov <lav@altlinux.ru> 1.4.1-alt1
- add initial man page file
- epm-filelist: add todo for less
- epm-search: add -- before search arg for support search "-some"
- improve whatprovides and whatdepends support

* Sun Aug 04 2013 Vitaly Lipatov <lav@altlinux.ru> 1.4.0-alt1
- query-package: make epmqp case insensitive
- epm-search: introduce grep extra args in search
- epm-search: output used grep command too
- epm-checkpkg: use erc when possible
- epm-query_package: allow grep sequence
- epm-search: try to colorize output
- add conary package manager support
- introduce epm-whatprovides

* Wed Jul 24 2013 Vitaly Lipatov <lav@altlinux.ru> 1.3.1-alt1
- epm-packages: add size sort support for rpm and dpkg
- fix epm query for non rpm/deb systems
- epm-install: rewrite pkg_(non)installed for get correct return status

* Thu Jul 11 2013 Vitaly Lipatov <lav@altlinux.ru> 1.3.0-alt1
- slackware: fix repo update, fix install pkg from file
- query, packages: print out in name-version format
- remove: add support for remove by package file
- remove: improve remove versioned packages via apt and yum

* Sat Jun 29 2013 Vitaly Lipatov <lav@altlinux.ru> 1.2.9-alt1
- fix simulate for ArchLinux and old yum
- small fixes

* Wed Jun 26 2013 Vitaly Lipatov <lav@altlinux.ru> 1.2.8-alt1
- add epmql short command for epm -ql
- autoremove: add --auto support for yum
- epm-simulate: rewrite check yum result with store_output

* Wed Jun 19 2013 Vitaly Lipatov <lav@altlinux.ru> 1.2.7-alt1
- add epmu == epm update command
- serv: fix without param checking
- serv: fixes for systemd after real use
- epm-install: fix Slackware install with sudocmd_foreach
- epm-install: do not fall to hi level if rpm is already installed

* Tue Apr 30 2013 Vitaly Lipatov <lav@altlinux.ru> 1.2.6-alt1
- epm Install: do package base update only if really need install something

* Thu Mar 21 2013 Vitaly Lipatov <lav@altlinux.ru> 1.2.5-alt1
- distr_info: add more correct support for Gentoo
- epm-install: add check for zypper's --no-gpg-checks
- epm-install: more strong installed status
- add Install command (update packages repo info and install package)

* Mon Mar 04 2013 Vitaly Lipatov <lav@altlinux.ru> 1.2.4-alt1
- epm-install: add support for direct install ebuild
- realize epm simulate for emerge
- fix autoremove, check, clean, etc.
- many fixes for npackd
- add epm whatdepends, provides commands

* Fri Feb 22 2013 Vitaly Lipatov <lav@altlinux.ru> 1.2.3-alt1
- add initial aura support
- epm-install: fix skip-installed for old Debian

* Wed Feb 20 2013 Vitaly Lipatov <lav@altlinux.ru> 1.2.2-alt1
- epm-checkpkg: add experimental case instead function call
- epm-simulate: accept Exiting on user Command (Fedora 17)
- epm-checkpkg: add support for check installed package integrity
- epm: do not add to pkg_files if filename has not dot (it is not package file)

* Tue Feb 19 2013 Vitaly Lipatov <lav@altlinux.ru> 1.2.1-alt1
- initial support for kernel-update
- add support ipkg on OpenWRT
- add support homebrew on MacOS
- add check for separate_installed
- small fixes

* Thu Feb 14 2013 Vitaly Lipatov <lav@altlinux.ru> 1.2.0-alt1
- epm-reinstall: fallback to install if the command is the same
- epm-install: realize already installed with is_installed for any distro
- epm-install: allow nodeps and force to pacman commands
- epm-query: optimize, use --short
- epm-simulate: fix for yum without --assumeno
- epm-packages: add short support for pacman
- epm-remove: add --nodeps support for dpkg

* Tue Feb 12 2013 Vitaly Lipatov <lav@altlinux.ru> 1.1.9-alt1
- fix install with dpkg
- add initial release-upgrade command
- add more pacman commands
- epm-packages: add --short support for dpkg and rpm
- add cerv alias for serv support

* Mon Feb 11 2013 Vitaly Lipatov <lav@altlinux.ru> 1.1.8-alt1
- add epm programs command (lists installed programs, detected by desktop files)
- add initial support for short output (just package name, without version-release)
- add short commands epmqi epmcl
- small fixes

* Tue Feb 05 2013 Vitaly Lipatov <lav@altlinux.ru> 1.1.7-alt1
- epm-install: user --force-confold for dpkg/apt on Debian/Ubunti in auto mode
- epm-autoremove: use apt-get autoremove
- serv-status: fix systemd support
- epm-simulate: skip simulate if zypper does not have --dry-run
- epm-install: try install with rpm before zypper use
- epm-install: fall to standalone apt install for fix deps

* Sat Feb 02 2013 Vitaly Lipatov <lav@altlinux.ru> 1.1.6-alt1
- epm-install: fix fallback from low level to hi level install
- serv: add support for FORCESERVICE
- add initial support for DNF package manager
- add epm Upgrade command (epm update && upgrade)

* Tue Jan 29 2013 Vitaly Lipatov <lav@altlinux.ru> 1.1.5-alt1
- serv: add systemd detect
- fix check for empty args
- epm-install: with --nodeps do not fallback on apt-get during install from file

* Tue Jan 01 2013 Vitaly Lipatov <lav@altlinux.ru> 1.1.4-alt1
- fix broken autoremove: rename epm-autoclean to epm-autoremove

* Thu Dec 27 2012 Vitaly Lipatov <lav@altlinux.ru> 1.1.3-alt1
- add initial deepsolver support
- checkpkg: print checking details, add 7z and rar support

* Thu Dec 13 2012 Vitaly Lipatov <lav@altlinux.ru> 1.1.2-alt1
- serv: allow additional params for start, stop and try_restart
- spec: replace @VERSION@ in serv too
- add print our commands to bash completion, to print usage

* Mon Dec 10 2012 Vitaly Lipatov <lav@altlinux.ru> 1.1.1-alt1
- serv: add usage command
- add README
- add initial bash_completion

* Mon Dec 10 2012 Vitaly Lipatov <lav@altlinux.ru> 1.1.0-alt3
- change license to AFGPLv3

* Sun Dec 09 2012 Vitaly Lipatov <lav@altlinux.ru> 1.1.0-alt2
- fix install links

* Sat Dec 08 2012 Vitaly Lipatov <lav@altlinux.ru> 1.1.0-alt1
- move included script to /usr/share/eepm
- introduce serv command for system services management
- add pack_in_onefile.sh: pack scripts on one file

* Sat Dec 08 2012 Vitaly Lipatov <lav@altlinux.ru> 1.0.7-alt1
- add epmq command as alias to epm -q (epm query)
- epm: rearrange command help
- epm-remove: warning about no support remove by package file

* Sat Nov 24 2012 Vitaly Lipatov <lav@altlinux.ru> 1.0.6-alt1
- epm: add changelog (cl) command
- add support for work without tput, with uncompat tput, allow USETTY=0 for disable tput use
- epm: write verbose output to stderr
- epm-filelist: add support for filelist of file package
- epm-query: add support for query file package
- epm-info: rewrite for support low level and hi level package info
- epm-simulate: return 0 if all needed packages are already installed

* Mon Oct 29 2012 Vitaly Lipatov <lav@altlinux.ru> 1.0.5-alt1
- epm-simulate: fix for non numeric version on Slackware (libjpeg-v8a)
- epm: intoduce autoremove command
- epm-search_file: do not use less
- epm-query_file: query package for every full path, not only last

* Fri Oct 26 2012 Vitaly Lipatov <lav@altlinux.ru> 1.0.4-alt1
- epm-simulate: fix simulate for yum
- epm-simulate: realize simulate for slackware
- epm-search: fix search for multiple packages in slackware
- epm-query: fix query for multiple names
- epm-query_file: more clean output on Slackware
- epm-simulate: print out result of the check

* Mon Oct 22 2012 Vitaly Lipatov <lav@altlinux.ru> 1.0.3-alt1
- rewrite set_sudo, skip SUDO if env. var EPMNOSUDO is not empty
- add initial support for window package manager Chocolatey
- add initial support for windows package manager Npackd
- epm-filelist: print package file list for slackware
- epm-query_file: add slackware support (thanks, bormant)
- distr_info: grep version from /etc/slackware-version  (thanks, bormant)
- set_sudo: print fatal error if needed absent sudo
- use full path to slackpkg/installpkg/removepkg on Slackware (thanks, bormant)
- epm-remove: add support for --show-command-only (thanks, bormant)
- epm-repolist: fix grep source list (thanks, bormant)

* Tue Sep 18 2012 Vitaly Lipatov <lav@altlinux.ru> 1.0.2-alt1
- replace all docmd $SUDO with sudocmd call
- fix install package rpm-build-altlinux-compat via package fullname

* Tue Sep 18 2012 Vitaly Lipatov <lav@altlinux.ru> 1.0.1-alt1
- epm: add --force support for install
- drop extra dependencies
- introduce epm requires|deplist
- install: yum local install is obsoleted, use just yum install

* Fri Aug 17 2012 Vitaly Lipatov <lav@altlinux.ru> 1.0.0-alt1
- release 1.0
- upgrade: add support for additional options
- filelist: add error for non installed packages
- use apt-repo on ALT Linux for repo manipulation
- repolist: print url on mandriva

* Tue Aug 07 2012 Vitaly Lipatov <lav@altlinux.ru> 0.9.7-alt1
- epm: fix use epm_packages
- simulate: return 2 if have no work
- install: support --auto for install files too
- install: run pacman for files with --noconfirm

* Mon Aug 06 2012 Vitaly Lipatov <lav@altlinux.ru> 0.9.6-alt1
- query: default realization via epm package list
- simulate: it is ok to run with empty list
- query_file: try search in global base if failed in installed
- search_file: realize search_file on ALT Linux via grep local contents_index
- remove: allow fallback to next level if target does not supported
- install files: allow fallback to hilevel install, add urpm support

* Sat Aug 04 2012 Vitaly Lipatov <lav@altlinux.ru> 0.9.5-alt1
- epm-install: add show-command-only support
- epm: update commands variations
- query_file: make output from dpkg like rpm -q
- epm-packages: allow filter list packages by one name

* Fri Aug 03 2012 Vitaly Lipatov <lav@altlinux.ru> 0.9.4-alt1
- add query package (-qp) support
- print command example in stderr
- add eepm link
- epm-info: try print info for installed package
- fix slackpkg install/reinstall/remove/simulate

* Thu Aug 02 2012 Vitaly Lipatov <lav@altlinux.ru> 0.9.3-alt1
- use slackpkg instead pkgtool for Slackware package manager name
- add missed command for Gentoo, Slackware, FreeBSD improve repo management commands
- fix using local with dash
- add --nodeps support for rpm in install/remove

* Wed Aug 01 2012 Vitaly Lipatov <lav@altlinux.ru> 0.9.2-alt1
- remove: try remove via low level command first
- install: drop DISTRNAME using
- add Slackware and add more distr in search

* Sat Jul 28 2012 Vitaly Lipatov <lav@altlinux.ru> 0.9.1-alt1
- epm-simulate: add support for --skip-installed
- add more distr in epm -i, epm -e and add some bugs in epm -e
- add initial Slackware support (pkgtool)

* Fri Jul 27 2012 Vitaly Lipatov <lav@altlinux.ru> 0.9-alt1
- epm: add --nodeps options recognize
- add showcmd in addition to docmd
- add ArchLinux support (pacman) to all commands

* Fri Jul 27 2012 Vitaly Lipatov <lav@altlinux.ru> 0.8-alt1
- rename package to eepm
- add upm alias
- epm info fix: on apt, add: on yum
- add some Gentoo support, add some commands

* Thu Jul 26 2012 Vitaly Lipatov <lav@altlinux.ru> 0.7-alt1
- add commands: addrepo, removerepo, search_file, info, update some other
- epm: fill epm_cmd only one time
- epm: fix pkg_files, pkg_names fills
- epm-search: fix search on Mandriva
- search: rewrite with PMTYPE using
- add fix behaviour to check command

* Sun Jul 22 2012 Vitaly Lipatov <lav@altlinux.ru> 0.6-alt1
- add --skip-installed for skip aready installed packages
- epm-install: fix return status
- epm: fix commands, add missed checkpkg
- install/reinstall: try use rpm for files
- use PMTYPE and SUDO

* Sat Jul 21 2012 Vitaly Lipatov <lav@altlinux.ru> 0.5-alt1
- add quiet mode (no print commands before run)
- add color support for output
- add reinstall, fix epm -ql
- epm: get commands and options description from the code
- rewrite query_file, port rpmqf

* Fri Jul 20 2012 Vitaly Lipatov <lav@altlinux.ru> 0.4-alt1
- update TODO
- add check and repolist commands
- improve command description and add more commands
- docmd: use # under root account
- add print version

* Thu Jul 19 2012 Vitaly Lipatov <lav@altlinux.ru> 0.3-alt1
- add 'epm -ql, epm dist-upgrade'
- fix epm -qa, epm -qf, epm -s, epm -q
- add epm-packages
- epm-install full rewrite
- epm: improve help and add non interactive mode support

* Thu Jul 19 2012 Vitaly Lipatov <lav@altlinux.ru> 0.2-alt1
- cleanup spec, fix autorequires
- add distr_info (renamed distr_vendor)
- rewrite install, simulate, checkpkg

* Wed Jul 18 2012 Vitaly Lipatov <lav@altlinux.ru> 0.1-alt1
- initial build for ALT Linux Sisyphus

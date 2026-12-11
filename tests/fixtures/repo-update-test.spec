Name: eepm-repo-update-test
Version: %{pkgversion}
Release: 1
Summary: Test package for epm repo pkgupdate
License: Public Domain
Group: Development/Other
BuildArch: noarch

%description
Test package for epm repo pkgupdate.

%install
mkdir -p %buildroot/usr/share/eepm-repo-update-test
echo %{version} > %buildroot/usr/share/eepm-repo-update-test/version

%files
/usr/share/eepm-repo-update-test/version

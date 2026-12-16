#!/bin/sh

TAR="$1"
RETURNTARNAME="$2"

. $(dirname $0)/common.sh

# TAR is the official Orion Flatpak bundle (com.doublone.Orion).
# erc unpacks it via ostree (no flatpak runtime needed) into a directory
# such as orion-linux-x86_64.
epm assure ostree || fatal
erc "$TAR" || fatal

APPDIR="$(find . -maxdepth 3 -type f -path '*/bin/oriongtk' | head -n1 | sed 's|/bin/oriongtk$||')"
[ -n "$APPDIR" ] && [ -d "$APPDIR" ] || fatal "Can't find Orion in the extracted Flatpak bundle"

VERSION="$(grep -oE 'release version="[^"]+"' "$APPDIR"/share/metainfo/com.doublone.Orion.metainfo.xml 2>/dev/null | head -n1 | sed 's/.*"\([^"]*\)".*/\1/')"
[ -n "$VERSION" ] || fatal "Can't detect Orion version"

ARCH="$(epm print info -a)"
case "$ARCH" in
    x86_64)
        RUNTIME_LIBDIR=x86_64-linux-gnu
        TARGET_GLIBC_VERSION=GLIBC_2.2.5
        ;;
    aarch64)
        RUNTIME_LIBDIR=aarch64-linux-gnu
        TARGET_GLIBC_VERSION=GLIBC_2.17
        ;;
    *)
        fatal "Unsupported architecture for $PRODUCT: $ARCH"
        ;;
esac

mkdir -p opt usr/bin usr/share/applications usr/share/icons/hicolor usr/share/metainfo || fatal

# The whole /app tree becomes /opt/$PRODUCT.
mv "$APPDIR" opt/$PRODUCT || fatal

# Drop files used only for upstream builds and debugging.
rm -rf "opt/$PRODUCT/lib64/cmake" "opt/$PRODUCT/lib64/pkgconfig" \
    "opt/$PRODUCT/lib/libbacktrace.la" \
    "opt/$PRODUCT/bin/app.gdbserver.sh" "opt/$PRODUCT/bin/unifdef" "opt/$PRODUCT/bin/unifdefall" || fatal
rmdir "opt/$PRODUCT/lib" 2>/dev/null ||:

# Orion's oriongtk needs GLIBCXX_3.4.36, newer than ALT's system libstdc++.
# Bundle the GNOME 51 runtime libstdc++ privately; it only needs glibc <= 2.38.
REPO="$(mktemp -d)" || fatal
trap 'rm -rf "$REPO"' EXIT
trap 'exit 1' HUP INT TERM

eget -O "$REPO/flathub.flatpakrepo" https://dl.flathub.org/repo/flathub.flatpakrepo || fatal
prepare_flatpak_runtime "$REPO" "$REPO/flathub.flatpakrepo" "runtime/org.gnome.Platform/$ARCH/51"
COMMIT="$FLATPAK_RUNTIME_COMMIT"
LIBPATH="/files/lib/$RUNTIME_LIBDIR"

# Flathub rejects libostree's default User-Agent with HTTP 403.
USER_AGENT_HEADER='User-Agent=Flatpak/1.15.0'
ostree pull --repo="$REPO" --http-header="$USER_AGENT_HEADER" \
    --subpath="$LIBPATH/libstdc++.so.6" flathub "$COMMIT" || fatal
LIBFILE="$(ostree ls --repo="$REPO" "$COMMIT" "$LIBPATH/libstdc++.so.6" | sed -n 's/.* -> \(libstdc++\.so\.6\.[0-9.]*\)$/\1/p')"
[ -n "$LIBFILE" ] || fatal "Can't resolve libstdc++.so.6 in GNOME 51"
ostree pull --repo="$REPO" --http-header="$USER_AGENT_HEADER" \
    --subpath="$LIBPATH/$LIBFILE" flathub "$COMMIT" || fatal
ostree cat --repo="$REPO" "$COMMIT" "$LIBPATH/$LIBFILE" > "opt/$PRODUCT/lib64/libstdc++.so.6" || fatal
chmod 755 "opt/$PRODUCT/lib64/libstdc++.so.6" || fatal
rm -rf "$REPO" || fatal
trap - EXIT HUP INT TERM

# liborion_core.so requires GLIBC_2.44 solely for cosh/sinh from libm.so.6.
# Those functions have existed since GLIBC_2.2.5 on x86_64 and GLIBC_2.17 on
# aarch64. Re-version just those symbols to the existing libm entry and remove
# the GLIBC_2.44 version requirement, otherwise the library won't load on
# distros with older glibc.
epm assure python3 || fatal "python3 is required to patch liborion_core.so"
a='' python3 - "opt/$PRODUCT/lib64/liborion_core.so" "$TARGET_GLIBC_VERSION" <<'EOF_PATCH' || fatal "Can't patch liborion_core.so GLIBC_2.44 requirement"
import struct
import sys

path, target_version = sys.argv[1], sys.argv[2]

with open(path, "rb") as fh:
    data = bytearray(fh.read())

if data[:4] != b"\x7fELF" or data[4] != 2 or data[5] != 1:
    sys.exit("%s: not a little-endian ELF64 file" % path)

try:
    shoff = struct.unpack_from("<Q", data, 0x28)[0]
    shentsize = struct.unpack_from("<H", data, 0x3a)[0]
    shnum = struct.unpack_from("<H", data, 0x3c)[0]
    shstrndx = struct.unpack_from("<H", data, 0x3e)[0]

    def section(i):
        return struct.unpack_from("<IIQQQQIIQQ", data, shoff + i * shentsize)

    shstr = section(shstrndx)
    shstrtab = data[shstr[4]:shstr[4] + shstr[5]]
    sections = {}
    for i in range(shnum):
        sec = section(i)
        name = shstrtab[sec[0]:].split(b"\0", 1)[0].decode()
        sections[name] = sec

    dynstr_sec = sections[".dynstr"]
    dynsym_sec = sections[".dynsym"]
    versym_sec = sections[".gnu.version"]
    verneed_sec = sections[".gnu.version_r"]
    dynstr = data[dynstr_sec[4]:dynstr_sec[4] + dynstr_sec[5]]

    def string_at(offset):
        return dynstr[offset:].split(b"\0", 1)[0].decode()

    verneed_off = verneed_sec[4]
    verneed_end = verneed_off + verneed_sec[5]
    off = verneed_off
    found_need = None
    while off < verneed_end:
        vn_version, vn_cnt, vn_file, vn_aux, vn_next = struct.unpack_from("<HHIII", data, off)
        filename = string_at(vn_file)
        aux_first = off + vn_aux
        aux = aux_first
        aux_entries = []
        for _ in range(vn_cnt):
            vna_hash, vna_flags, vna_other, vna_name, vna_next = struct.unpack_from("<IHHII", data, aux)
            aux_entries.append((aux, vna_hash, vna_other, string_at(vna_name), vna_next))
            if not vna_next:
                break
            aux += vna_next
        if filename == "libm.so.6":
            old_entries = [e for e in aux_entries if e[3] == "GLIBC_2.44"]
            if old_entries:
                target_entries = [e for e in aux_entries if e[3] == target_version]
                if not target_entries:
                    sys.exit("%s: libm.so.6 has no %s version entry" % (path, target_version))
                found_need = (off, vn_cnt, vn_aux, aux_first, old_entries[0], aux_entries, target_entries[0])
                break
        if not vn_next:
            break
        off += vn_next

    if found_need is None:
        sys.exit(0)

    vn_off, vn_cnt, vn_aux_field, aux_first, old_entry, aux_entries, target_entry = found_need
    old_aux, old_hash, old_index, old_name, old_next = old_entry
    target_index = target_entry[2]

    nsyms = dynsym_sec[5] // 24
    versym_off = versym_sec[4]
    allowed = {"cosh", "sinh"}
    bad = []
    reversioned = []
    for i in range(nsyms):
        st_name = struct.unpack_from("<I", data, dynsym_sec[4] + i * 24)[0]
        name = string_at(st_name)
        ver = struct.unpack_from("<H", data, versym_off + i * 2)[0]
        if (ver & 0x7fff) == old_index:
            reversioned.append(name)
            if name not in allowed:
                bad.append(name)
            ver = (ver & 0x8000) | target_index
            struct.pack_into("<H", data, versym_off + i * 2, ver)
    if bad:
        sys.exit("%s: unsupported symbols require GLIBC_2.44: %s" % (path, ", ".join(sorted(set(bad)))))
    if not reversioned:
        sys.exit("%s: no symbols use GLIBC_2.44 version index %d" % (path, old_index))

    if vn_cnt <= 1:
        sys.exit("%s: can't remove the only libm.so.6 version requirement" % path)
    if old_aux == aux_first:
        if not old_next:
            sys.exit("%s: broken libm.so.6 version chain" % path)
        struct.pack_into("<I", data, vn_off + 8, vn_aux_field + old_next)
    else:
        prev = None
        for entry in aux_entries:
            if entry[0] == old_aux:
                break
            prev = entry
        if prev is None:
            sys.exit("%s: can't find previous libm.so.6 version requirement" % path)
        # vna_next is relative to its own entry (at offset 12 in Elf64_Vernaux),
        # so add the distance to the following requirement.
        new_next = prev[4] + old_next if old_next else 0
        struct.pack_into("<I", data, prev[0] + 12, new_next)
    struct.pack_into("<H", data, vn_off + 2, vn_cnt - 1)

    with open(path, "wb") as fh:
        fh.write(data)
    print("Patched %s: %s from %s -> %s" % (path, ", ".join(sorted(set(reversioned))), old_name, target_version))
except SystemExit:
    raise
except Exception as exc:
    sys.exit("%s: failed to patch GLIBC_2.44 requirement: %s" % (path, exc))
EOF_PATCH

# Native launcher: use Orion's private libraries, including the matching C++ runtime.
cat <<EOF >usr/bin/$PRODUCT
#!/bin/sh
ORION=/opt/$PRODUCT
export LD_LIBRARY_PATH="\$ORION/lib64:\$ORION/lib\${LD_LIBRARY_PATH:+:\$LD_LIBRARY_PATH}"
export XDG_DATA_DIRS="\$ORION/share:\${XDG_DATA_DIRS:-/usr/local/share:/usr/share}"
exec "\$ORION/bin/oriongtk" "\$@"
EOF
chmod 755 usr/bin/$PRODUCT || fatal

if [ -f "opt/$PRODUCT/share/applications/com.doublone.Orion.desktop" ] ; then
    mv "opt/$PRODUCT/share/applications/com.doublone.Orion.desktop" usr/share/applications/ || fatal
    subst "s|^Exec=.*|Exec=$PRODUCT|" usr/share/applications/com.doublone.Orion.desktop
    if grep -q '^TryExec=' usr/share/applications/com.doublone.Orion.desktop ; then
        subst "s|^TryExec=.*|TryExec=$PRODUCT|" usr/share/applications/com.doublone.Orion.desktop
    else
        echo "TryExec=$PRODUCT" >> usr/share/applications/com.doublone.Orion.desktop
    fi
else
    fatal "Can't find Orion desktop file in the Flatpak bundle"
fi

cp -a opt/$PRODUCT/share/icons/hicolor/. usr/share/icons/hicolor/ 2>/dev/null ||:
cp opt/$PRODUCT/share/metainfo/com.doublone.Orion.metainfo.xml usr/share/metainfo/ ||:

rm -rf .ostree-repo app_checkout || fatal
PKGNAME=$PRODUCT-$VERSION.tar
erc pack $PKGNAME opt usr || fatal

cat <<EOF >$PKGNAME.eepm.yaml
name: $PRODUCT
version: $VERSION
group: Networking/WWW
license: Commercial - Third party EULA
url: https://github.com/DoublOne-Studios/orion-linux
summary: Orion Web Browser by DoublOne Studios
description: Orion is a privacy-focused web browser maintained by DoublOne Studios, built on WebKitGTK 6.0 and GTK4/libadwaita.
EOF

return_tar $PKGNAME

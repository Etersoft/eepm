#!/bin/sh

TAR="$1"
RETURNTARNAME="$2"

. $(dirname $0)/common.sh

APP_ID=dev.boxxy.BoxxyTerminal
REF="app/$APP_ID/x86_64/stable"
REPO_URL="https://boxxy-dev.github.io/boxxy-flatpak-remote/repo"

[ -s "$TAR" ] || fatal "Missing Boxxy OSTree config"

a='' ostree --repo=.ostree-repo init --mode=bare-user-only || fatal "Can't init OSTree repository"
a='' ostree --repo=.ostree-repo remote add --no-gpg-verify boxxy "$REPO_URL" || fatal "Can't add Boxxy repository"
a='' ostree --repo=.ostree-repo pull boxxy "$REF" || fatal "Can't pull $REF"
commit=$(a='' ostree --repo=.ostree-repo rev-parse "$REF") || fatal "Can't resolve $REF"
a='' ostree --repo=.ostree-repo checkout --user-mode "$commit" app_checkout || fatal "Can't checkout $REF"

APP_DIR=app_checkout/files
METAINFO="$APP_DIR/share/metainfo/$APP_ID.metainfo.xml"
VERSION=$(sed -n 's/.*<release[[:space:]][^>]*version="\([0-9][0-9.]*\)".*/\1/p' "$METAINFO" | head -n1)
[ -n "$VERSION" ] || fatal "Can't read Boxxy version from $METAINFO"

INSTALL_DIR=/opt/boxxy-terminal
mkdir -p ".$INSTALL_DIR/lib" usr/bin || fatal

install -Dm755 "$APP_DIR/bin/boxxy-terminal" ".$INSTALL_DIR/boxxy-terminal" || fatal
install -Dm755 "$APP_DIR/libexec/boxxy-agent" ".$INSTALL_DIR/boxxy-agent" || fatal

# Bundle only libstdc++ from the GNOME runtime; glibc, libm and the loader
# stay system-provided.
RUNTIME=$(sed -n '/^\[Application\]$/,/^\[/s/^runtime=//p' app_checkout/metadata)
printf '%s\n' "$RUNTIME" | grep -Eq '^org\.gnome\.Platform/x86_64/[A-Za-z0-9._-]+$' || fatal "Unsupported Boxxy runtime: $RUNTIME"
RUNTIME_REF="runtime/$RUNTIME"
RUNTIME_LIBDIR=x86_64-linux-gnu
REPO="$(mktemp -d)" || fatal
trap 'rm -rf "$REPO"' EXIT
trap 'exit 1' HUP INT TERM

eget -O "$REPO/flathub.flatpakrepo" https://dl.flathub.org/repo/flathub.flatpakrepo || fatal
prepare_flatpak_runtime "$REPO" "$REPO/flathub.flatpakrepo" "$RUNTIME_REF"
COMMIT="$FLATPAK_RUNTIME_COMMIT"
LIBPATH="/files/lib/$RUNTIME_LIBDIR"

# Flathub rejects libostree's default User-Agent with HTTP 403.
USER_AGENT_HEADER='User-Agent=Flatpak/1.15.0'
a='' ostree pull --repo="$REPO" --http-header="$USER_AGENT_HEADER" \
    --subpath="$LIBPATH/libstdc++.so.6" flathub "$COMMIT" || fatal
LIBFILE="$(ostree ls --repo="$REPO" "$COMMIT" "$LIBPATH/libstdc++.so.6" | sed -n 's/.* -> \(libstdc++\.so\.6\.[0-9.]*\)$/\1/p')"
[ -n "$LIBFILE" ] || fatal "Can't resolve libstdc++.so.6 in GNOME 51"
a='' ostree pull --repo="$REPO" --http-header="$USER_AGENT_HEADER" \
    --subpath="$LIBPATH/$LIBFILE" flathub "$COMMIT" || fatal
ostree cat --repo="$REPO" "$COMMIT" "$LIBPATH/$LIBFILE" > ".$INSTALL_DIR/lib/libstdc++.so.6" || fatal
chmod 755 ".$INSTALL_DIR/lib/libstdc++.so.6" || fatal
rm -rf "$REPO" || fatal
trap - EXIT HUP INT TERM

# boxxy-terminal requires GLIBC_2.44 solely for cosh/sinh from libm.so.6.
# Those functions have existed since GLIBC_2.2.5 on x86_64. Re-version just
# those symbols to the existing libm entry and remove the GLIBC_2.44 version
# requirement, otherwise the binary won't load on distros with glibc 2.43.
epm assure python3 || fatal "python3 is required to patch Boxxy GLIBC_2.44 requirement"
for exe in boxxy-terminal boxxy-agent ; do
    a='' python3 - ".$INSTALL_DIR/$exe" GLIBC_2.2.5 <<'EOF_PATCH' || fatal "Can't patch $exe GLIBC_2.44 requirement"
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
done

for exe in boxxy-terminal boxxy-agent ; do
    cat > "usr/bin/$exe" <<EOF
#!/bin/sh
export LD_LIBRARY_PATH="$INSTALL_DIR/lib\${LD_LIBRARY_PATH:+:\$LD_LIBRARY_PATH}"
exec "$INSTALL_DIR/$exe" "\$@"
EOF
    chmod 755 "usr/bin/$exe" || fatal
done

install -Dm644 "$APP_DIR/share/applications/$APP_ID.desktop" "usr/share/applications/$APP_ID.desktop" || fatal
install -Dm644 "$METAINFO" "usr/share/metainfo/$APP_ID.metainfo.xml" || fatal
mkdir -p usr/share/icons || fatal
cp -a "$APP_DIR/share/icons/." usr/share/icons/ || fatal

rm -rf .ostree-repo app_checkout || fatal
PKGNAME="$PRODUCT-$VERSION.tar"
erc pack "$PKGNAME" opt usr || fatal "Can't pack $PKGNAME"

cat <<EOF >"$PKGNAME.eepm.yaml" || fatal
name: $PRODUCT
version: $VERSION
group: Terminals
license: MIT and LGPL-2.1-or-later
url: https://boxxy.dev/
summary: Boxxy Terminal
description: A GTK terminal emulator.
EOF

return_tar "$PKGNAME"

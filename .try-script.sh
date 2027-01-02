#!/bin/bash
set -u
zoi sync >/dev/null 2>&1; zoi install @core/python @core/patch @core/gnupg @core/diffutils @core/xz @core/bzip2 @core/gzip @core/tar --scope system --yes --keep-siblings >/dev/null 2>&1
R=$PWD; mkdir -p out; O=$PWD/out; W=$(mktemp -d); export GNUPGHOME=$W/gpg; mkdir -m700 "$GNUPGHOME"
dl() { curl -fsSL --retry 4 --retry-all-errors --max-time 600 "$1" -o "$2" || { echo "DL FAIL $1"; return 1; }; }
un() { mkdir -p "$2"; tar -xf "$1" -C "$2" --strip-components=1 --no-same-owner; }
cd "$W"
echo "##### meson"
mb=https://github.com/mesonbuild/meson/releases/download
dl $mb/1.13.1/meson-1.13.1.tar.gz m.tgz; dl $mb/1.13.1/meson-1.13.1.tar.gz.asc m.asc
gpg --list-packets m.asc 2>&1 | grep -E 'keyid|issuer|digest'
dl https://github.com/mesonbuild/meson/archive/refs/tags/1.13.1.tar.gz mg.tgz
sha512sum m.tgz mg.tgz
curl -fsSL https://src.fedoraproject.org/rpms/meson/raw/rawhide/f/sources; curl -fsSL https://src.fedoraproject.org/rpms/meson/raw/rawhide/f/meson.spec | grep -iE '^(Version|Source|Release|Patch)'
fh=$(curl -fsSL https://src.fedoraproject.org/rpms/meson/raw/rawhide/f/sources | sed -n 's/^SHA512 (\(meson-1.13.1.tar.gz\)) = //p'); [ -n "$fh" ] && dl "https://src.fedoraproject.org/repo/pkgs/meson/meson-1.13.1.tar.gz/sha512/$fh/meson-1.13.1.tar.gz" mf.tgz && sha512sum mf.tgz
un m.tgz mr; un mg.tgz mgd; [ -f mf.tgz ] && { un mf.tgz mfd; echo "fedora vs release:"; diff -rq mr mfd | head -20; diff -r mr mfd | head -80; }
echo "git vs release:"; diff -rq mr mgd | head -30
git ls-remote --tags https://github.com/mesonbuild/meson '1.13*'
echo "##### nodejs"
nb=https://nodejs.org/dist/v26.15.1
dl $nb/SHASUMS256.txt s.txt; dl $nb/SHASUMS256.txt.sig s.sig; gpg --list-packets s.sig 2>&1 | grep -E 'keyid|issuer'
git clone -q --depth 1 https://github.com/nodejs/release-keys rk; cat rk/keys.list | head -40; gpg --import rk/keys/*.asc 2>&1 | tail -3; gpg --verify s.sig s.txt 2>&1
curl -fsSL https://raw.githubusercontent.com/nodejs/node/v26.15.1/README.md | sed -n '/release keys/I,/Security release/p' | head -90
curl -fsSL https://raw.githubusercontent.com/nodejs/node/v26.15.1/doc/changelogs/CHANGELOG_V26.md | sed -n '/id="26.15.1"/,/id="26.15.0"/p' | head -60
try() { # name url patchdir patches...
  n=$1; u=$2; shift 2; dl "$u" "$n.src" || return; un "$n.src" "$n"; echo "##### patches $n"
  for p in "$@"; do echo "--- $p"; (cd "$n" && patch -Np1 -F2 -i "$R/core/$n/patches/$p" 2>&1 | grep -vE '^patching file'); done
  (cd "$n" && find . -name '*.rej' -exec sh -c 'echo "REJ $1"; cat "$1"' _ {} \;) > "$O/$n.rej"; }
try mokutil https://github.com/lcp/mokutil/archive/refs/tags/0.7.3.tar.gz 0001-remove-unused-int_to_b64.patch 0002-fix-openssl-4.0-compatibility.patch
try netpbm https://downloads.sourceforge.net/project/netpbm/super_stable/10.86.52/netpbm-10.86.52.tgz netpbm-CAN-2005-2471.patch netpbm-security-code.patch netpbm-security-scripts.patch
try shadow https://github.com/shadow-maint/shadow/releases/download/4.21.1/shadow-4.21.1.tar.xz shadow.patch
try parallel https://ftpmirror.gnu.org/gnu/parallel/parallel-20261222.tar.bz2 0001-remove-citation-things.patch
try rsync https://download.samba.org/pub/rsync/src/rsync-3.5.3.tar.gz 0001-syscall-skip-unsupported-symlink-chmod.patch
for n in mokutil netpbm shadow parallel; do mkdir -p $n.orig; un $n.src $n.orig; done
cp shadow.orig/etc/login.defs "$O/shadow-login.defs"; cp shadow.orig/man/login.defs.5.xml "$O/"; cp shadow.orig/src/Makefile.am "$O/shadow-src-Makefile.am"; cp shadow.orig/NEWS "$O/shadow-NEWS" 2>/dev/null
mkdir -p "$O/shadow-mk"; (cd shadow.orig; tar cf - etc/pam.d/Makefile.am man/Makefile.am man/*/Makefile.am) | tar xf - -C "$O/shadow-mk"
grep -n 'citation\|hall' parallel.orig/src/parallel > "$O/parallel-cit"; cp parallel.orig/src/parallel "$O/parallel.pl"
cp parallel.src "$O/p.tar.bz2"; dl https://ftpmirror.gnu.org/gnu/parallel/parallel-20261222.tar.bz2.sig p.sig && gpg --list-packets p.sig | grep keyid
curl -fsSL https://gitlab.archlinux.org/archlinux/packaging/packages/shadow/-/raw/main/PKGBUILD | grep -E 'pkgver=|pkgrel=|patch|configure|--' > "$O/arch-shadow"
cmpsrc() { dl "$2" $1.a; dl "$3" $1.b; un $1.a $1.ao; un $1.b $1.bo; }
cmpsrc shadow2 https://github.com/shadow-maint/shadow/releases/download/4.20.5/shadow-4.20.5.tar.xz https://github.com/shadow-maint/shadow/releases/download/4.21.1/shadow-4.21.1.tar.xz
(cd "$W"; diff -ruN shadow2.ao/etc shadow2.bo/etc; diff -u shadow2.ao/configure.ac shadow2.bo/configure.ac; diff -rq shadow2.ao/man/en shadow2.bo/man/en 2>/dev/null; diff -u shadow2.ao/libsubid/subid.h shadow2.bo/libsubid/subid.h; diff -u shadow2.ao/libsubid/Makefile.am shadow2.bo/libsubid/Makefile.am; diff -u shadow2.ao/src/Makefile.am shadow2.bo/src/Makefile.am) > "$O/shadow.diff"
cmpsrc tk https://downloads.sourceforge.net/project/tcl/Tcl/9.0.5/tk9.0.5-src.tar.gz https://downloads.sourceforge.net/project/tcl/Tcl/9.1.0/tk9.1.0-src.tar.gz
(cd tk.bo; ./unix/configure --help | sed -n '/Optional Features/,$p'; grep -n 'bidi' unix/configure.ac | head -40; sed -n 1,80p README.md; ls) > "$O/tk.txt" 2>&1
cmpsrc srt https://github.com/Haivision/srt/archive/v1.5.5.tar.gz https://github.com/Haivision/srt/archive/v1.5.7.tar.gz
(diff -u srt.ao/CMakeLists.txt srt.bo/CMakeLists.txt; diff -u srt.ao/srtcore/srt.h srt.bo/srtcore/srt.h) > "$O/srt.diff"
cmpsrc ucc https://github.com/openucx/ucc/archive/refs/tags/v1.9.0.tar.gz https://github.com/openucx/ucc/archive/refs/tags/v1.10.0.tar.gz
(diff -u ucc.ao/configure.ac ucc.bo/configure.ac; diff -u ucc.ao/src/ucc/api/ucc.h ucc.bo/src/ucc/api/ucc.h; sed -n 1,200p ucc.bo/NEWS) > "$O/ucc.diff"
cmpsrc uasm https://github.com/Terraspace/UASM/archive/refs/tags/v2.62.tar.gz https://github.com/Terraspace/UASM/archive/refs/tags/v2.63.tar.gz
diff -rq uasm.ao uasm.bo > "$O/uasm.diff"; diff -ru uasm.ao uasm.bo | grep -v '^Binary' | head -400 >> "$O/uasm.diff"
cmpsrc mok https://github.com/lcp/mokutil/archive/refs/tags/0.7.2.tar.gz https://github.com/lcp/mokutil/archive/refs/tags/0.7.3.tar.gz; diff -ru mok.ao mok.bo | head -700 > "$O/mok.diff"
cmpsrc net https://downloads.sourceforge.net/project/netpbm/super_stable/10.86.51/netpbm-10.86.51.tgz https://downloads.sourceforge.net/project/netpbm/super_stable/10.86.52/netpbm-10.86.52.tgz; diff -ru net.ao net.bo > "$O/net.diff"
cmpsrc sh https://github.com/google/shaderc/archive/v2026.1.tar.gz https://github.com/google/shaderc/archive/v2026.5.tar.gz; (diff -u sh.ao/CHANGES sh.bo/CHANGES; diff -u sh.ao/CMakeLists.txt sh.bo/CMakeLists.txt; diff -u sh.ao/libshaderc_util/CMakeLists.txt sh.bo/libshaderc_util/CMakeLists.txt; diff -u sh.ao/glslc/CMakeLists.txt sh.bo/glslc/CMakeLists.txt; cat sh.bo/DEPS) > "$O/shaderc.diff"
cmpsrc ssh https://cdn.openbsd.org/pub/OpenBSD/OpenSSH/portable/openssh-10.6p2.tar.gz https://cdn.openbsd.org/pub/OpenBSD/OpenSSH/portable/openssh-10.7p2.tar.gz; (diff -u ssh.ao/configure.ac ssh.bo/configure.ac; diff -u ssh.ao/sshd_config ssh.bo/sshd_config; diff -u ssh.ao/ssh_config ssh.bo/ssh_config; diff -u ssh.ao/Makefile.in ssh.bo/Makefile.in) > "$O/ssh.diff"
rm -f "$O/p.tar.bz2"
ls -la "$O"

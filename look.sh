#!/bin/bash
# look.sh LIST : "PKG VERSION" lines. Prints N|pkg-ver-rel|path|needed,... for each ELF file of Arch's package.
pacman -Sy --noconfirm --needed binutils libarchive >/dev/null 2>&1; readelf --version | head -1
M=https://geo.mirror.pkgbuild.com; A=https://archive.archlinux.org/packages
one() {
	p=$1 v=$2; d=$(mktemp -d); cd "$d" || return
	f=$(pacman -Sp --print-format '%l' "$p" -dd 2>/dev/null | tail -1); u=
	case ${f##*/} in "$p-$v"-*|"$p-"[0-9]:"$v"-*) u=$M/${f#*://*/} ;; esac
	if [ -z "$u" ]; then
		n=$(curl -sfL --retry 4 "$A/${p:0:1}/$p/" | grep -oE "href=\"$p-([0-9]+(:|%3A))?${v//./\\.}-[0-9.]+-(x86_64|any)\.pkg\.tar\.(zst|xz)\"" | cut -d'"' -f2 | sort -V | tail -1)
		[ -n "$n" ] && u=$A/${p:0:1}/$p/$n
	fi
	if [ -z "$u" ]; then echo "MISSING|$p|$v|arch has ${f##*/}"; else
		curl -sfL --retry 4 -o x "$u" || curl -sfL --retry 4 -o x "$A/${p:0:1}/$p/${u##*/}" || { echo "NODOWNLOAD|$p|$u"; return; }
		mkdir t; bsdtar -xf x -C t; echo "OK|$p|${u##*/}|$(stat -c %s x)"
		(cd t; find . -type f -size +200c -print0 | while IFS= read -r -d '' e; do
			[ "$(head -c4 "$e" | od -An -c | tr -d ' ')" = '177ELF' ] || continue
			echo "N|$p|${e#.}|$(readelf -d "$e" 2>/dev/null | sed -n 's/.*(NEEDED).*\[\(.*\)\]/\1/p' | paste -sd,)|$(readelf -d "$e" 2>/dev/null | sed -n 's/.*(SONAME).*\[\(.*\)\]/\1/p')"
		done
		find . -type l -name '*.so*' | while read -r e; do echo "L|$p|${e#.}|$(readlink "$e")"; done)
	fi
	cd /; rm -rf "$d"
}
export -f one; export M A
xargs -P4 -L1 bash -c 'one "$0" "$1" > /tmp/o.$$; flock /tmp/lk cat /tmp/o.$$' < "$1"
echo LOOK-DONE

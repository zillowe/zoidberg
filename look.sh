#!/bin/bash
# look.sh LIST : "NAME URL"; compares the tests of each release with those of the one before (26.08.x, the minor before, or the version before).
pacman -Sy --noconfirm --needed diffutils >/dev/null 2>&1
for c in diff awk bsdtar curl; do command -v $c >/dev/null || { echo "no $c"; exit 1; }; done
one() {
	n=$1 u=$2; d=$(mktemp -d); cd "$d" || return; f=${u##*/}; v=${f%.tar.*}; t=${v%-*}; v=${v##*-}; B=https://download.kde.org
	ls_() { curl -sfL --retry 3 "$1" | grep -oE "href=\"[^\"]+\"" | cut -d'"' -f2; }
	case $u in
	*/release-service/*) for q in 3 2 1 0; do p="$B/Attic/release-service/26.08.$q/src/$t-26.08.$q.tar.xz"; for x in "$p" "${p/Attic/stable}"; do curl -sfIL -o /dev/null "$x" && break 2; x=; done; done ;;
	*/frameworks/*) m=${v%.*}; m=6.$((${m#6.} - 1)); for x in "$B/stable/frameworks/$m/$n-$m.0.tar.xz" "$B/Attic/frameworks/$m/$n-$m.0.tar.xz"; do curl -sfIL -o /dev/null "$x" && break; x=; done ;;
	*/plasma/*) for q in 5 4 3 2 1 0; do for x in $B/{stable,Attic}/plasma/6.7.$q/$n-6.7.$q.tar.xz; do curl -sfIL -o /dev/null "$x" && break 2; x=; done; done ;;
	*) b=${u%/*}/; x=$(ls_ "$b" | grep -E "^$n-[0-9.]+\.tar\.xz$" | sort -V | grep -B1 -F "$f" | head -1); [ "$x" = "$f" ] && x=; [ -n "$x" ] && x=$b$x ;;
	esac
	[ -n "$x" ] || { echo "@@NOPREV|$n|$v"; rm -rf "$d"; return; }
	curl -sfL --retry 4 -o n "$u" && curl -sfL --retry 4 -o o "$x" || { echo "@@NODOWNLOAD|$n"; rm -rf "$d"; return; }
	mkdir a b; bsdtar -xf o -C a --strip-components 1; bsdtar -xf n -C b --strip-components 1; echo "@@OK|$n|${x##*/}"
	diff -rNU3 a b | awk -v n="$n" '/^diff -r/{f=$NF; k=(f ~ /\/(auto|unit)?tests?\// || f ~ /[Tt]est[^\/]*\.(cpp|h|qml)$/) && f ~ /\.(cpp|h|qml|py|sh)$|CMakeLists\.txt$/; if(k)print "@@FILE|" n "|" f; next} k && /^[+]/{print substr($0,1,260)}'
	cd /; rm -rf "$d"
}
export -f one
xargs -P4 -L1 bash -c 'one "$0" "$1" > /tmp/o.$$ 2>&1; flock /tmp/lk cat /tmp/o.$$' < "$1" > found.txt
grep '^@@[ON]' found.txt; grep -c '^@@FILE' found.txt; wc -c found.txt; xz -9 found.txt; echo LOOK-DONE

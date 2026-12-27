#!/bin/bash
# look.sh LIST : "NAME URL" lines. Prints T|name|file:line:text for lines of upstream's tests that may need something a build has not.
R='__FILE__|registerService\(|QDesktopServices|openUrl\(|QNetworkAccessManager|https?://[a-z0-9]|QFont\(|QFontDatabase|QFontMetrics|waitForWindow(Active|Exposed)|XTEST|QX11|xcb|wayland|QMediaPlayer|QAudio|QSound|QTextToSpeech|KGlobalAccel|KWallet|QProcess|findExecutable|gpg|GNUPG|QTimeZone|QLocale|setlocale|QSystemTray|KCrash|QtWebEngine|QWebEngine|QOpenGL|QQuick(View|Window|Widget)|QSqlDatabase|akonadi|/etc/|/usr/|/home/|/proc/'
one() {
	n=$1 u=$2; d=$(mktemp -d); cd "$d" || return
	curl -sfL --retry 4 -o x "$u" || { echo "NODOWNLOAD|$n|$u"; rm -rf "$d"; return; }
	mkdir t; bsdtar -xf x -C t --strip-components 1; cd t; echo "OK|$n|$(sha256sum ../x | cut -c1-12)"
	mapfile -t D < <(find . -type d \( -iname 'autotest*' -o -iname 'test' -o -iname 'tests' -o -iname 'unittest*' \) -not -path '*/po/*' | sort)
	[ ${#D[@]} -gt 0 ] && find "${D[@]}" -type f \( -name '*.cpp' -o -name '*.h' -o -name '*.qml' -o -name '*.py' -o -name '*.sh' \) -print0 | sort -zu | xargs -0 -r grep -nIHE "$R" 2>/dev/null | grep -vE 'SPDX|://(www\.)?gnu\.org|^\S+:\s*(//|\*)' | cut -c1-230 | awk -F: -v n="$n" '++c[$1]<=14{print "T|" n "|" $0}'
	find . -name CMakeLists.txt -print0 | xargs -0 grep -nHE 'add_test|ecm_add_test|RUN_SERIAL|TEST_NAME|DISABLED|TIMEOUT|akonadi_add|add_akonadi' | cut -c1-200 | sed "s/^/C|$n|/"
	cd /; rm -rf "$d"
}
export -f one; export R
xargs -P4 -L1 bash -c 'one "$0" "$1" > /tmp/o.$$ 2>&1; flock /tmp/lk cat /tmp/o.$$' < "$1" | tee /tmp/all | wc -c
cp /tmp/all found.txt; cut -d'|' -f1 found.txt | sort | uniq -c; xz -9 found.txt; echo LOOK-DONE

#BLOCK
			n="$(find "$ROOT/usr/lib/libreoffice" -type f | wc -l)"
			test "$n" -gt 0
			find "$ROOT/usr/lib/libreoffice" \( -name '*.mo' -o -name '*.xcd' \) | grep -q .
		

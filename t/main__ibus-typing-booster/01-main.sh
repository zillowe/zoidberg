export SRC='ibus-typing-booster-2.31.6'
#BLOCK
		for f in "$SRC"/engine/*.py "$SRC"/setup/*.py; do
			python3 -m py_compile "$f"
		done
		(cd "$SRC/engine" && LC_ALL=C.UTF-8 python3 -c 'import itb_util_core, hunspell_suggest')
		test -x "$ROOT/usr/lib/ibus/ibus-engine-typing-booster"
		test -x "$ROOT/usr/lib/ibus/ibus-setup-typing-booster"
		test -x "$ROOT/usr/bin/emoji-picker"
		grep -q '/usr/lib/ibus/ibus-engine-typing-booster' "$ROOT/usr/share/ibus/component/typing-booster.xml"
		d="$ROOT/usr/share/ibus-typing-booster/data"
		gzip -t "$d/UnicodeData.txt.gz" "$d/emoji-test.txt.gz" "$d/annotations/en.xml.gz"
		test -f "$ROOT/usr/share/glib-2.0/schemas/org.freedesktop.ibus.engine.typing-booster.gschema.xml"
	

#BLOCK
			lo="$ROOT/usr/lib/libreoffice/program"
			w="$(mktemp -d "$PWD/lo-test.XXXXXX")"
			export HOME="$w" SAL_USE_VCLPLUGIN=svp
			profile="-env:UserInstallation=file://$w/profile"
			printf 'Hello from LibreOffice\n' > "$w/t.txt"
			printf 'a,b\n1,2\n3,4\n' > "$w/t.csv"
			cd "$w"
			"$lo/soffice" "$profile" --headless --convert-to odt t.txt
			"$lo/soffice" "$profile" --headless --convert-to pdf t.odt
			"$lo/soffice" "$profile" --headless --convert-to ods t.csv
			"$lo/soffice" "$profile" --headless --convert-to xlsx t.ods
			"$lo/soffice" "$profile" --headless --convert-to odp t.odt
			test -s t.odt && test -s t.ods && test -s t.xlsx && test -s t.odp
			head -c 5 t.pdf | grep -q '%PDF-'
			unzip -p t.ods content.xml | grep -q '<table:table-cell'
			sp="$(ls -d "$ROOT"/usr/lib/python3*/site-packages)"
			PYTHONPATH="$sp:$lo" URE_BOOTSTRAP="vnd.sun.star.pathname:$lo/fundamentalrc" \
				python3 -c 'import uno, unohelper; print(uno.getComponentContext())'
			cd - >/dev/null
			rm -rf "$w"
			test -f "$ROOT/etc/libreoffice/sofficerc"
			test -f "$ROOT/usr/share/templates/soffice.odt.desktop"
			grep -rq '/usr/share/hunspell' "$ROOT/usr/lib/libreoffice/share/registry" "$ROOT/usr/lib/libreoffice/program" 2>/dev/null
			test ! -e "$lo/libvclplug_gtk3lo.so"
			test ! -e "$lo/libvclplug_qt6lo.so"
		

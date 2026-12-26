export VER='3.62.2'
#BLOCK
			(cd build && ctest --force-new-ctest-process --output-on-failure)
			ls "$ROOT"/usr/lib/libedataserver-1.2.so.* >/dev/null
			readelf -d "$(ls "$ROOT"/usr/lib/libebook-contacts-1.2.so.* | head -1)" | grep -q 'libphonenumber'
			ls "$ROOT"/usr/lib/libedataserverui-1.2.so.* >/dev/null
			test -x "$ROOT/usr/lib/evolution-source-registry"
			test -f "$ROOT/usr/lib/systemd/user/evolution-source-registry.service"
			notify="$(find "$ROOT/usr/lib" -name evolution-alarm-notify -type f | head -1)"
			readelf -d "$notify" | grep -q 'libcanberra-gtk3'
			test -s "$ROOT/usr/lib/girepository-1.0/EDataServer-1.2.typelib"
		

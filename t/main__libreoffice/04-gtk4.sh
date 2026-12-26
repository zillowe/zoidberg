export PLUGIN='gtk4'
export NEEDS='libgtk-4'
#BLOCK
			f="$ROOT/usr/lib/libreoffice/program/libvclplug_$PLUGIN""lo.so"
			test -e "$f"
			readelf -d "$f" | grep -q "$NEEDS"
		

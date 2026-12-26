export PLUGIN='gtk3'
export NEEDS='libgtk-3'
#BLOCK
			f="$ROOT/usr/lib/libreoffice/program/libvclplug_$PLUGIN""lo.so"
			test -e "$f"
			readelf -d "$f" | grep -q "$NEEDS"
		

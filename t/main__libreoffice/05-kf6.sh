export PLUGIN='qt6'
export NEEDS='libQt6Widgets'
#BLOCK
			f="$ROOT/usr/lib/libreoffice/program/libvclplug_$PLUGIN""lo.so"
			test -e "$f"
			readelf -d "$f" | grep -q "$NEEDS"
		

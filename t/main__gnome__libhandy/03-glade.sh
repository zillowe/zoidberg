export VER='1.8.3'
export SRC='libhandy-1.8.3'
#BLOCK
			xmllint --noout "$ROOT/usr/share/glade/catalogs/libhandy-1.xml"
			readelf -d "$ROOT/usr/lib/glade/modules/libglade-handy-1.so" | grep -q 'libgladeui-2'
		

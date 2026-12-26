export VER='1.18.6'
#BLOCK
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			flatpak="$ROOT/usr/bin/flatpak"
			"$flatpak" --version | grep -F "$VER"
			export FLATPAK_USER_DIR="$PWD/flatpak-user"
			"$flatpak" --user remote-add --if-not-exists flathub \
				"$ROOT/usr/share/flatpak/remotes.d/flathub.flatpakrepo"
			"$flatpak" --user remotes --columns=name | grep -qx flathub
			grep -q '^u! flatpak ' "$ROOT/usr/lib/sysusers.d/flatpak.conf"
			readelf -d "$ROOT/usr/lib/libflatpak.so.0" | grep -q 'libostree-1'
			readelf -d "$ROOT/usr/bin/flatpak" | grep -q 'libappstream'
			test -x "$ROOT/usr/lib/flatpak-system-helper"
			test -s "$ROOT/usr/lib/girepository-1.0/Flatpak-1.0.typelib"
			test -f "$ROOT/etc/profile.d/flatpak-bindir.sh"
			ls "$ROOT"/usr/share/man/man1/flatpak.1* >/dev/null
		

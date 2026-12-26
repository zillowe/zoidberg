local version = ZOI.VERSION or "0.30"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Alpine Linux's sha512sums and Gentoo's Manifest. Upstream does not
-- sign releases.
local sha512 =
	"f7543582122256826cd01d0f5673e1e58d979941a93906400182305463d6166855cb51f35c56d807a56dc20b7a64f7ce4391368d24990c1b70782a7d0b4429c2"

-- As Arch Linux builds it (backends built in as modules loaded on demand:
-- PulseAudio, ALSA and null, no OSS; Arch's multi-backend patch, patches/, so
-- a sound falls back from PulseAudio to ALSA; the boot and shutdown sound
-- units for systemd), but from the 0.30 release instead of Arch Linux's git
-- snapshot (a snapshot is not allowed in core), with the GTK 3 parts and
-- Arch's xinitrc.d script loading the GTK module in X sessions outside
-- GNOME. patches/0002 is Fedora Linux's backport of the snapshot's commit
-- that keeps the GTK parts from treating Wayland displays as X11 ones. The
-- GNOME 2 login and logout sound entries (usr/share/gnome, usr/share/gdm)
-- are not shipped, as Arch Linux's snapshot no longer installs them. Not
-- built: the GTK 2 parts (GTK 2 is not packaged; Arch builds none either),
-- the GStreamer backend (off in Arch Linux too) and the gtk-doc API
-- reference. The sound lookup cache uses tdb (main/tdb), as Arch Linux. The event sounds come from
-- @core/sound-theme-freedesktop. Split (Arch Linux ships one package, with
-- GTK 3 optional):
--   main: libcanberra, its backends, canberra-boot and the systemd units
--   gtk3: libcanberra-gtk3, the GTK 3 module, canberra-gtk-play and the
--         xinitrc.d script

local gtk3_files = {
	"etc/X11/xinit/xinitrc.d/40-libcanberra-gtk-module.sh",
	"usr/bin/canberra-gtk-play",
	"usr/include/canberra-gtk.h",
	"usr/lib/gnome-settings-daemon-3.0",
	"usr/lib/gtk-3.0",
	"usr/lib/libcanberra-gtk3.so*",
	"usr/lib/pkgconfig/libcanberra-gtk3.pc",
	"usr/share/vala/vapi/libcanberra-gtk.vapi",
}

metadata({
	name = "libcanberra",
	repo = "core",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "A small and lightweight implementation of the XDG Sound Theme Specification",
	website = "https://0pointer.de/lennart/projects/libcanberra/",
	git = "https://git.0pointer.net/libcanberra.git",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Lennart Poettering",
		website = "https://0pointer.de/lennart/",
	},
	sub_packages = { "main", "gtk3" },
	main_subs = { "main" },
	sub_bins = {
		main = { "canberra-boot" },
		gtk3 = { "canberra-gtk-play" },
	},
	sub_provides = {
		main = { "libcanberra.so" },
		gtk3 = { "libcanberra-gtk3.so" },
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libcanberra.so.0" },
			hints = { dnf = "libcanberra", pacman = "libcanberra" },
		},
		gtk3 = {
			libs = { "libcanberra-gtk3.so.0" },
			hints = { dnf = "libcanberra-gtk3", pacman = "libcanberra" },
		},
	},
	tags = { "c", "library", "audio", "sound", "freedesktop" },
	sources = {
		{
			url = {
				"https://0pointer.de/lennart/projects/libcanberra/libcanberra-" .. version .. ".tar.xz",
				"https://dev.alpinelinux.org/archive/libcanberra/libcanberra-" .. version .. ".tar.xz",
			},
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/alsa/lib:dev",
					"zoi:@core/gcc",
					"zoi:@core/libogg:dev",
					"zoi:@core/libtool",
					"zoi:@core/libvorbis:dev",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/pulseaudio:dev",
					"zoi:@core/sed",
					"zoi:@core/systemd",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@main/gnome/gtk3:dev",
					"zoi:@main/tdb:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/alsa/lib",
					"zoi:@core/glibc",
					-- libltdl, which loads the backends
					"zoi:@core/libtool",
					"zoi:@core/libvorbis",
					"zoi:@core/pulseaudio:libs",
					"zoi:@core/sound-theme-freedesktop",
					"zoi:@core/systemd:libs",
					"zoi:@main/tdb",
				},
				optional = {
					"zoi:@core/libcanberra:gtk3: event sounds for GTK 3 programs and canberra-gtk-play",
				},
			},
			gtk3 = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libcanberra",
					"zoi:@core/xorg/libx11",
					"zoi:@main/gnome/gtk3",
				},
			},
		},
	},
})

local src = "libcanberra-" .. version

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/0001-multi-backend.patch"
			patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/0002-gtk-wayland-displays.patch"
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, {
		"--sysconfdir=/etc",
		"--localstatedir=/var",
		"--disable-static",
		"--with-builtin=dso",
		"--enable-null",
		"--disable-oss",
		"--enable-alsa",
		"--enable-pulse",
		"--enable-udev",
		"--disable-gstreamer",
		"--disable-gtk",
		"--enable-gtk3",
		"--enable-tdb",
		"--disable-lynx",
		"--disable-gtk-doc",
		"--with-systemdsystemunitdir=/usr/lib/systemd/system",
		})
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- As Arch Linux, installed serially and without libtool archives (the
	-- backend modules are loaded by name with libltdl), with Arch's
	-- xinitrc.d script. Installed whole, then each sub-package keeps its
	-- files.
	sh.run(
		[[
		make -C "$SRC" -j1 DESTDIR="$ROOT" install
		find "$ROOT/usr/lib" -name '*.la' -delete
		rm -rf "$ROOT/usr/share/gnome" "$ROOT/usr/share/gdm"
		install -Dm755 "$PKGLUADIR/files/40-libcanberra-gtk-module.sh" \
			"$ROOT/etc/X11/xinit/xinitrc.d/40-libcanberra-gtk-module.sh"
	]],
		{ SRC = src }
	)
	if sub == "main" then
		files.remove(gtk3_files)
	elseif sub == "gtk3" then
		files.keep(gtk3_files)
	end
	zlicense(src .. "/LGPL")
end

function test(args)
	local sub = (args and args.sub) or "main"
	-- The GTK 3 library and module link GTK 3; canberra-gtk-play needs a
	-- display, so it is only checked to link the library.
	if sub == "gtk3" then
		sh.run([[
			readelf -d "$ROOT/usr/lib/libcanberra-gtk3.so.0" | grep -qF '[libgtk-3.so.0]'
			readelf -d "$ROOT/usr/lib/gtk-3.0/modules/libcanberra-gtk3-module.so" | grep -qF '[libcanberra-gtk3.so.0]'
			test -e "$ROOT/usr/lib/gtk-3.0/modules/libcanberra-gtk-module.so"
			readelf -d "$ROOT/usr/bin/canberra-gtk-play" | grep -qF '[libcanberra-gtk3.so.0]'
			grep -qF 'gtk+-3.0' "$ROOT/usr/lib/pkgconfig/libcanberra-gtk3.pc"
			sh -n "$ROOT/etc/X11/xinit/xinitrc.d/40-libcanberra-gtk-module.sh"
			grep -q GDK_IS_X11_DISPLAY "$SRC/src/canberra-gtk.c"
		]], { SRC = src })
		return true
	end
	-- The staged library opens a context with the null backend and the
	-- backends are installed as modules.
	sh.run([[
		ls "$ROOT"/usr/lib/libcanberra-*/libcanberra-pulse.so >/dev/null
		ls "$ROOT"/usr/lib/libcanberra-*/libcanberra-alsa.so >/dev/null
		ls "$ROOT"/usr/lib/libcanberra-*/libcanberra-multi.so >/dev/null
		test -f "$ROOT/usr/lib/systemd/system/canberra-system-bootup.service"
		w="$(mktemp -d "$PWD/canberra-test.XXXXXX")"
		cat > "$w/t.c" <<'C'
#include <canberra.h>
int main(void)
{
	ca_context *c;
	if (ca_context_create(&c) != CA_SUCCESS)
		return 1;
	if (ca_context_set_driver(c, "null") != CA_SUCCESS)
		return 2;
	if (ca_context_open(c) != CA_SUCCESS)
		return 3;
	ca_context_destroy(c);
	return 0;
}
C
		gcc -I"$ROOT/usr/include" "$w/t.c" -o "$w/t" -L"$ROOT/usr/lib" -lcanberra
		# The path of the backends is compiled in.
		d="$(basename "$ROOT"/usr/lib/libcanberra-*/)"
		ln -s "$ROOT/usr/lib/$d" "/usr/lib/$d"
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$w/t"
		rm "/usr/lib/$d"
		rm -rf "$w"
		pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" libcanberra
		readelf -d "$ROOT/usr/lib/libcanberra.so.0" | grep -q 'libtdb'
		test ! -e "$ROOT/usr/bin/canberra-gtk-play"
	]])
	return true
end

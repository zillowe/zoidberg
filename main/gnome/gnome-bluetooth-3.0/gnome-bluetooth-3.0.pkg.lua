local version = ZOI.VERSION or "47.2"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file
-- (sha512, gnome-bluetooth). GNOME publishes no signature for it (Arch
-- Linux builds the git tag, unsigned).
local sha512 = "bd86e314afa6979655e643c8d7566504b92ec0b29ad44d1a9bd12e67913b9dad44b3ed57ef67330abe368948ba0e14e59a8fd2bb2a542252a8b885f8c4aee413"
local major = version:match("^(%d+)")

-- GNOME's Bluetooth support libraries, as Arch Linux builds its
-- gnome-bluetooth-3.0: libgnome-bluetooth-3.0 (the BlueZ client GNOME Shell
-- uses for its quick settings, with pairing agents, battery levels through
-- UPower and notifications), libgnome-bluetooth-ui-3.0 (the GTK 4 and
-- libadwaita settings widget gnome-control-center embeds, with sounds
-- through GSound), bluetooth-sendto (OBEX file sending through
-- bluez's obexd), their introspection data, the API reference (gtk-doc)
-- and the translations. Upstream's tests (python-dbusmock) run in test() as
-- Arch Linux runs them.
--   main: the libraries, typelibs, bluetooth-sendto and translations
--   dev:  headers, .so links, pkg-config files and GIRs
--   docs: the API reference

metadata({
	name = "gnome-bluetooth-3.0",
	repo = "main/gnome",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "GNOME Bluetooth Subsystem",
	website = "https://gitlab.gnome.org/GNOME/gnome-bluetooth",
	git = "https://gitlab.gnome.org/GNOME/gnome-bluetooth",
	license = "GPL-2.0-or-later AND LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Bastien Nocera and the GNOME Bluetooth contributors",
		website = "https://gitlab.gnome.org/GNOME/gnome-bluetooth",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = { "bluetooth-sendto" },
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libgnome-bluetooth-3.0.so", "libgnome-bluetooth-ui-3.0.so" },
		dev = {},
		docs = {},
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
			commands = { "bluetooth-sendto" },
			libs = { "libgnome-bluetooth-3.0.so.13", "libgnome-bluetooth-ui-3.0.so.13" },
			hints = { dnf = "gnome-bluetooth-libs", pacman = "gnome-bluetooth-3.0", apt = "libgnome-bluetooth-3.0-13" },
		},
	},
	tags = { "c", "library", "bluetooth", "gnome", "gtk4" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/gnome-bluetooth/"
					.. major
					.. "/gnome-bluetooth-"
					.. version
					.. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/gnome-bluetooth/"
					.. major
					.. "/gnome-bluetooth-"
					.. version
					.. ".tar.xz",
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
					"zoi:@core/docbook-xsl",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/gtk-doc",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/systemd",
					"zoi:@main/gnome/gsound:dev",
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/gnome/libadwaita:dev",
					"zoi:@main/libnotify:dev",
					"zoi:@main/upower:dev",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/dbus",
			"zoi:@main/python/pygobject",
			"zoi:@main/python/python-dbusmock",
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/bluez",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/systemd:libs",
					"zoi:@main/gnome/gsound",
					"zoi:@main/gnome/gtk4",
					"zoi:@main/gnome/libadwaita",
					"zoi:@main/libnotify",
					"zoi:@main/upower",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/gnome/gnome-bluetooth-3.0",
					"zoi:@main/gnome/gtk4:dev",
				},
			},
			docs = {},
		},
	},
})

local src = "gnome-bluetooth-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libgnome-bluetooth-3.0.so",
	"usr/lib/libgnome-bluetooth-ui-3.0.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
}
local docs_files = { "usr/share/gtk-doc" }

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Dgtk_doc=true" })
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.remove(dev_files)
		files.remove(docs_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "docs" then
		files.keep(docs_files)
	end

	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.LIB")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (python-dbusmock), as Arch Linux runs them,
		-- then the staged libraries and typelibs.
		main = [[
			meson test -C build --print-errorlogs
			test -x "$ROOT/usr/bin/bluetooth-sendto"
			ls "$ROOT"/usr/lib/libgnome-bluetooth-3.0.so.* >/dev/null
			ls "$ROOT"/usr/lib/libgnome-bluetooth-ui-3.0.so.* >/dev/null
			test -s "$ROOT/usr/lib/girepository-1.0/GnomeBluetooth-3.0.typelib"
		]],
		dev = [[
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion gnome-bluetooth-3.0)" = "$VER"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion gnome-bluetooth-ui-3.0)" = "$VER"
			test -s "$ROOT/usr/share/gir-1.0/GnomeBluetooth-3.0.gir"
		]],
		docs = [[test -d "$ROOT/usr/share/gtk-doc/html"]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end

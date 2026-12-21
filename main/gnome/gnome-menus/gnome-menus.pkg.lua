local version = ZOI.VERSION or "3.38.1"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball (generated configure script); the hash matches
-- Fedora's sources file (sha512). Arch Linux builds the signed git tag;
-- the tarball itself is not signed.
local sha512 = "88ae9f91f9e6f3886f79e5d0f3f41e76b71ae26f85ccc6ca8e802113591454b5aae89289a6653d753c987a1affaf9841028a26f757f0c922e260c7a6acd2570f"
local series = version:match("^(%d+%.%d+)")

-- The freedesktop.org menu specification implementation GNOME uses, as
-- Arch Linux builds it: libgnome-menu-3 with its introspection data, the
-- gnome-applications.menu layout and the desktop directory entries
-- (GNOME Shell's Apps Menu extension reads them). Built with --as-needed
-- linking, as Arch. Upstream's tests (make check) run in test().
--   main: the library, typelib, menu layout and translations
--   dev:  headers, .so link, pkg-config file and GIR

metadata({
	name = "gnome-menus",
	repo = "main/gnome",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "GNOME menu specifications",
	website = "https://gitlab.gnome.org/GNOME/gnome-menus",
	git = "https://gitlab.gnome.org/GNOME/gnome-menus",
	license = "GPL-2.0-or-later AND LGPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The GNOME Project",
		website = "https://gitlab.gnome.org/GNOME/gnome-menus",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libgnome-menu-3.so" },
		dev = {},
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
			libs = { "libgnome-menu-3.so.0" },
			hints = { dnf = "gnome-menus", pacman = "gnome-menus", apt = "libgnome-menu-3-0" },
		},
	},
	tags = { "c", "library", "gnome", "menus", "freedesktop" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/gnome-menus/"
					.. series
					.. "/gnome-menus-"
					.. version
					.. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/gnome-menus/"
					.. series
					.. "/gnome-menus-"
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
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/gnome/gnome-menus",
				},
			},
		},
	},
})

local src = "gnome-menus-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libgnome-menu-3.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
}

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--sysconfdir=/etc",
			"--localstatedir=/var",
			"--disable-static",
		})
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[find "$ROOT/usr/lib" -name '*.la' -delete]])
	if sub == "main" then
		files.remove(dev_files)
	else
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.LIB")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (make check), as Arch Linux runs them, then the
		-- staged library and menu layout.
		main = [[
			make -C "$SRC" check
			test -e "$ROOT/usr/lib/libgnome-menu-3.so.0"
			test -s "$ROOT/usr/lib/girepository-1.0/GMenu-3.0.typelib"
			test -f "$ROOT/etc/xdg/menus/gnome-applications.menu"
		]],
		dev = [[
			test -f "$ROOT/usr/include/gnome-menus-3.0/gmenu-tree.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libgnome-menu-3.0)" = "$VER"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end

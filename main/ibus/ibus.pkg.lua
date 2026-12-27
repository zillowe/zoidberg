local version = ZOI.VERSION or "1.5.35"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (GitHub release asset); the hash matches
-- Alpine Linux's APKBUILD (sha512). The tarball is not signed (Arch Linux
-- builds the signed git tag).
local sha512 =
	"61596ea406d97d4da220c60ae0b5add4f8434fcf99051cc8765108d4ef6549d2ea8934b17ccdbf7c98e3ee2bc5efdef25af56f8ddf17a0a322efcbb8c119aa4d"

-- The Intelligent Input Bus (GNOME's input method framework), as Arch
-- Linux builds it: dconf settings, the Wayland input method client, the
-- GTK 3 panel and setup UI (Python, PyGObject), the GTK 3 and GTK 4 input
-- method modules, the emoji and Unicode dictionaries built from
-- @main/unicode-character-database, @main/unicode-emoji and the CLDR
-- annotations (@main/unicode-cldr), the introspection data and Vala
-- bindings, the gtk-doc API reference, no GTK 2 module, no memconf, no
-- Python 2, with the upstream fix Arch Linux applies for GTK 4 windows
-- closing on X11 (patches/0001). Split (Arch's package names in
-- brackets):
--   main:    ibus-daemon, the tools, panel, engines, dictionaries and
--            data [ibus]
--   libibus: libibus, its typelib and the PyGObject overrides [libibus]
--   dev:     headers, .so link, pkg-config file, GIR and Vala bindings
--            (Arch keeps them in libibus)
--   gtk3:    the GTK 3 input method module (Arch keeps it in ibus)
--   gtk4:    the GTK 4 input method module (Arch keeps it in ibus)
--   docs:    the API reference
-- GTK's hooks (@main/gnome/gtk3, gtk4) refresh the module caches. Upstream's
-- tests need a running session and display; as in Arch Linux they are not
-- run, and test() checks the staged programs and dictionaries.

-- First build: while true, the build goes without @main/gnome/gtk3,
-- @main/gnome/gtk4 and @main/libdbusmenu: no GTK 3 or GTK 4 input method
-- modules (--disable-gtk3 --disable-gtk4: the gtk3 and gtk4 sub-packages
-- ship only the licence), no GTK 3 panel, emoji picker or extension
-- (--disable-ui), no appindicator (--disable-appindicator) and no XIM
-- server ibus-x11 (--disable-xim: without GTK 3 it would need GTK 2).
-- ibus-daemon, the tools, ibus-setup, ibus-wayland, the engines and
-- dictionaries are built as always. GTK needs this package through its
-- dependencies, a cycle among packages never published before.
-- The dependencies only the full build has are wrapped in
-- full_build_only(...), last in their lists. Set false after the first
-- publish (history rewrite second pass).
local first_build = false

-- Its arguments, or nothing while first_build is true.
local function full_build_only(...)
	if first_build then
		return
	end
	return ...
end

metadata({
	name = "ibus",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Intelligent input bus for Linux/Unix",
	website = "https://github.com/ibus/ibus/wiki",
	git = "https://github.com/ibus/ibus",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Peng Huang, Takao Fujiwara and the IBus contributors",
		website = "https://github.com/ibus/ibus",
	},
	sub_packages = { "main", "libibus", "dev", "gtk3", "gtk4", "docs" },
	main_subs = { "main", "gtk3", "gtk4" },
	sub_bins = {
		main = { "ibus", "ibus-daemon", "ibus-setup" },
		libibus = {},
		dev = {},
		gtk3 = {},
		gtk4 = {},
		docs = {},
	},
	sub_provides = {
		main = {},
		libibus = { "libibus-1.0.so" },
		dev = {},
		gtk3 = {},
		gtk4 = {},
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
			commands = { "ibus", "ibus-daemon" },
			hints = { dnf = "ibus", pacman = "ibus", apt = "ibus" },
		},
		libibus = {
			libs = { "libibus-1.0.so.5" },
			hints = { dnf = "ibus-libs", pacman = "libibus", apt = "libibus-1.0-5" },
		},
		gtk3 = {
			hints = { dnf = "ibus-gtk3", pacman = "ibus", apt = "ibus-gtk3" },
		},
		gtk4 = {
			hints = { dnf = "ibus-gtk4", pacman = "ibus", apt = "ibus-gtk4" },
		},
	},
	tags = { "c", "input-method", "i18n", "desktop", "dbus" },
	sources = {
		{
			url = "https://github.com/ibus/ibus/releases/download/" .. version .. "/ibus-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
		{ path = "patches/0001-gtk4-fix-crash-closing-windows-on-Xorg.patch" },
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/dbus",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/gtk-doc",
					"zoi:@core/libxkbcommon",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					-- the directory of the user units (systemd.pc)
					"zoi:@core/systemd",
					"zoi:@core/vala",
					"zoi:@core/wayland",
					"zoi:@core/wayland-protocols",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxfixes:dev",
					"zoi:@core/xorg/libxi:dev",
					"zoi:@main/dconf:dev",
					"zoi:@main/iso-codes",
					"zoi:@main/libnotify:dev",
					"zoi:@main/python/pygobject",
					"zoi:@main/unicode-character-database",
					"zoi:@main/unicode-cldr:annotations",
					"zoi:@main/unicode-emoji",
					-- the input method modules, the panel, XIM and the
					-- appindicator
					full_build_only(
						"zoi:@main/gnome/gtk3:dev",
						"zoi:@main/gnome/gtk4:dev",
						"zoi:@main/libdbusmenu:dev"
					),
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
					"zoi:@core/hicolor-icon-theme",
					"zoi:@core/libxkbcommon",
					"zoi:@core/python",
					"zoi:@core/wayland",
					"zoi:@core/xorg/libx11",
					"zoi:@core/xorg/libxfixes",
					"zoi:@core/xorg/libxi",
					"zoi:@main/at-spi2-core",
					"zoi:@main/cairo",
					"zoi:@main/dconf",
					"zoi:@main/gdk-pixbuf2",
					"zoi:@main/ibus:libibus",
					"zoi:@main/iso-codes",
					"zoi:@main/libnotify",
					"zoi:@main/pango",
					"zoi:@main/python/pygobject",
					full_build_only(
						"zoi:@main/gnome/gtk3",
						"zoi:@main/libdbusmenu",
						"zoi:@main/libdbusmenu:gtk3"
					),
				},
			},
			libibus = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
				},
				optional = {
					"zoi:@main/python/pygobject:for Python integration",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/ibus:libibus",
				},
			},
			gtk3 = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@main/ibus",
					full_build_only("zoi:@main/gnome/gtk3"),
				},
			},
			gtk4 = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@main/ibus",
					full_build_only("zoi:@main/gnome/gtk4"),
				},
			},
			docs = {},
		},
	},
})

local src = "ibus-" .. version
local lib_files = {
	"usr/lib/libibus-1.0.so.*",
	"usr/lib/girepository-1.0",
	"usr/lib/python3*/site-packages/gi/overrides/IBus.py",
}
local dev_files = {
	"usr/include",
	"usr/lib/libibus-1.0.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
	"usr/share/vala",
}
local gtk3_files = { "usr/lib/gtk-3.0" }
local gtk4_files = { "usr/lib/gtk-4.0" }
local docs_files = { "usr/share/gtk-doc" }

function prepare()
	once.run("prepared", function()
		sh.run(
			[[cd "$SRC" && patch -Np1 -i ../0001-gtk4-fix-crash-closing-windows-on-Xorg.patch]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--libexecdir=/usr/lib/ibus",
			"--sysconfdir=/etc",
			"--localstatedir=/var",
			"--enable-dconf",
			"--enable-wayland",
			"--enable-gtk-doc",
			"--disable-gtk2",
			first_build and "--disable-gtk3" or "--enable-gtk3",
			first_build and "--disable-gtk4" or "--enable-gtk4",
			first_build and "--disable-xim" or "--enable-xim",
			first_build and "--disable-appindicator" or "--enable-appindicator",
			"--disable-memconf",
			first_build and "--disable-ui" or "--enable-ui",
			-- Its dialog needs GTK 3.
			first_build and "--disable-emoji-dict" or "--enable-emoji-dict",
			"--enable-unicode-dict",
			"--enable-introspection",
			"--enable-vala",
			"--disable-python2",
			"--with-python=python3",
			"--with-ucd-dir=/usr/share/unicode/",
			-- The ibus tool and a test use libX11 without XIM too, but only
			-- XIM's check for it sets X11_LIBS.
			first_build and "LIBS=-lX11" or nil,
		})
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[find "$ROOT/usr/lib" -name '*.la' -delete]])
	-- The first build has no GTK modules: main has none to remove, and
	-- gtk3 and gtk4 keep nothing but the licence.
	if sub == "main" then
		files.remove(lib_files)
		files.remove(dev_files)
		if not first_build then
			files.remove(gtk3_files)
			files.remove(gtk4_files)
		end
		files.remove(docs_files)
	elseif sub == "libibus" then
		files.keep(lib_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "gtk3" then
		files.keep(first_build and {} or gtk3_files)
	elseif sub == "gtk4" then
		files.keep(first_build and {} or gtk4_files)
	elseif sub == "docs" then
		files.keep(docs_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			export LD_LIBRARY_PATH="$SRC/src/.libs"
			"$ROOT/usr/bin/ibus-daemon" --version | grep -F "$VER"
			"$ROOT/usr/bin/ibus" version | grep -F "$VER"
			test -s "$ROOT/usr/share/ibus/dicts/unicode-names.dict"
			if [ "$FIRST_BUILD" = 0 ]; then
				test -x "$ROOT/usr/lib/ibus/ibus-ui-gtk3"
				test -s "$ROOT/usr/share/ibus/dicts/emoji-en.dict"
				test -x "$ROOT/usr/lib/ibus/ibus-extension-gtk3"
				test -x "$ROOT/usr/lib/ibus/ibus-x11"
				readelf -d "$ROOT/usr/lib/ibus/ibus-ui-gtk3" | grep -F 'libdbusmenu-gtk3.so'
			fi
			test -x "$ROOT/usr/lib/ibus/ibus-wayland"
			test -f "$ROOT/usr/share/glib-2.0/schemas/org.freedesktop.ibus.gschema.xml"
		]],
		libibus = [[
			test -e "$ROOT/usr/lib/libibus-1.0.so.5"
			test -s "$ROOT/usr/lib/girepository-1.0/IBus-1.0.typelib"
			ls "$ROOT"/usr/lib/python3*/site-packages/gi/overrides/IBus.py >/dev/null
		]],
		dev = [[
			test -f "$ROOT/usr/include/ibus-1.0/ibus.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion ibus-1.0)" = "$VER"
			test -s "$ROOT/usr/share/gir-1.0/IBus-1.0.gir"
		]],
		-- The first build has no GTK modules.
		gtk3 = [[
			if [ "$FIRST_BUILD" = 0 ]; then
				readelf -d "$ROOT"/usr/lib/gtk-3.0/3.0.0/immodules/im-ibus.so | grep -q 'libibus-1.0'
			fi
		]],
		gtk4 = [[
			if [ "$FIRST_BUILD" = 0 ]; then
				readelf -d "$ROOT"/usr/lib/gtk-4.0/4.0.0/immodules/libim-ibus.so | grep -q 'libibus-1.0'
			fi
		]],
		docs = [[test -s "$ROOT/usr/share/gtk-doc/html/ibus/index.html"]],
	}
	sh.run(checks[sub], {
		SRC = src,
		VER = version,
		FIRST_BUILD = first_build and "1" or "0",
	})
	return true
end

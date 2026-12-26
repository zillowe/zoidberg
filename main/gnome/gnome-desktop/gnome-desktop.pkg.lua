local version = ZOI.VERSION or "51.0"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball, which carries the qrcodegen subproject (Fedora
-- builds the QR code library from it offline); the hash matches Fedora's
-- sources file (sha512, gnome-desktop3). GNOME publishes no signature for
-- it (Arch Linux builds the git tag, unsigned).
local sha512 =
	"0f8cc0546ad5922068a262d8bd6ffe83fb74f7e5736f66c1cbf02f6af91136415ee24bef0674a26270859cdf8569c0522501615240a52d0c2cb0b5855d1c39ff"
local major = version:match("^(%d+)")

-- The API shared by the GNOME desktop components, as Arch Linux builds its
-- gnome-desktop pkgbase: libgnome-desktop-4 (the sandboxed thumbnailer,
-- through bubblewrap and seccomp, locale and keyboard layout data from
-- iso-codes and xkeyboard-config, the wall clock, the idle monitor),
-- libgnome-bg-4 (backgrounds), libgnome-qr-4 and libgnome-qr-gtk-4 (QR
-- codes), their introspection data, the desktop-wide help pages, the API
-- reference (gtk-doc) and the translations. Without the debug tools, as Arch.
-- Not built: the legacy GTK 3 library libgnome-desktop-3 (Arch's
-- gnome-desktop package), which nothing in Zoidberg uses
-- (-Dlegacy_library=false); add a gtk3 sub-package when something needs it.
-- Split as Arch Linux's pkgbase (gnome-desktop-4 and gnome-desktop-common
-- together, as they always install together here):
--   main: the libraries, typelibs, help pages and translations
--         (Arch's gnome-desktop-4 and gnome-desktop-common)
--   dev:  headers, .so links, pkg-config files and GIRs
--   docs: the API reference (Arch's gnome-desktop-docs)

metadata({
	name = "gnome-desktop",
	repo = "main/gnome",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Library with common API for various GNOME modules",
	website = "https://gitlab.gnome.org/GNOME/gnome-desktop",
	git = "https://gitlab.gnome.org/GNOME/gnome-desktop",
	license = "GPL-2.0-or-later AND LGPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The GNOME Project",
		website = "https://gitlab.gnome.org/GNOME/gnome-desktop",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = {
			"libgnome-bg-4.so",
			"libgnome-desktop-4.so",
			"libgnome-qr-4.so",
			"libgnome-qr-gtk-4.so",
		},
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
			libs = { "libgnome-desktop-4.so.2", "libgnome-bg-4.so.2" },
			hints = { dnf = "gnome-desktop4", pacman = "gnome-desktop-4", apt = "libgnome-desktop-4-2t64" },
		},
	},
	tags = { "c", "library", "gnome", "desktop" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/gnome-desktop/"
					.. major
					.. "/gnome-desktop-"
					.. version
					.. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/gnome-desktop/"
					.. major
					.. "/gnome-desktop-"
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
					"zoi:@core/gtk-doc",
					"zoi:@core/itstool",
					"zoi:@core/libseccomp",
					"zoi:@core/libxkbcommon",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/systemd",
					"zoi:@core/xkeyboard-config",
					"zoi:@main/cairo:dev",
					"zoi:@main/gdk-pixbuf2:dev",
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/gsettings-desktop-schemas:dev",
					"zoi:@main/iso-codes",
				},
			},
		},
	},
	test = {
		required = {
			-- dbus-run-session, the tests' session bus, and their display
			"zoi:@core/dbus",
			"zoi:@main/xorg/xvfb",
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					-- The thumbnailer sandbox.
					"zoi:@core/bubblewrap",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libseccomp",
					"zoi:@core/libxkbcommon",
					"zoi:@core/systemd:libs",
					"zoi:@core/xkeyboard-config",
					"zoi:@main/cairo",
					"zoi:@main/gdk-pixbuf2",
					"zoi:@main/gnome/gtk4",
					"zoi:@main/gsettings-desktop-schemas",
					"zoi:@main/iso-codes",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/gdk-pixbuf2:dev",
					"zoi:@main/gnome/gnome-desktop",
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/gsettings-desktop-schemas:dev",
				},
			},
			docs = {},
		},
	},
})

local src = "gnome-desktop-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libgnome-bg-4.so",
	"usr/lib/libgnome-desktop-4.so",
	"usr/lib/libgnome-qr-4.so",
	"usr/lib/libgnome-qr-gtk-4.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
}
local docs_files = { "usr/share/gtk-doc" }

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Ddebug_tools=false",
			"-Dgtk_doc=true",
			"-Dlegacy_library=false",
			"-Dinstalled_tests=false",
		})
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
		-- Upstream's tests on a private session bus and an Xvfb display
		-- (Arch Linux's check()), then the staged libraries and typelibs.
		-- The build environment runs no hooks, so its schemas are not
		-- compiled.
		main = [[
			export GSETTINGS_SCHEMA_DIR="$PWD/schemas"
			mkdir "$GSETTINGS_SCHEMA_DIR"
			glib-compile-schemas --targetdir="$GSETTINGS_SCHEMA_DIR" /usr/share/glib-2.0/schemas
			dbus-run-session xvfb-run -a -s '-nolisten local' \
				meson test -C build --print-errorlogs
			for l in bg desktop qr qr-gtk; do
				ls "$ROOT"/usr/lib/libgnome-$l-4.so.* >/dev/null
			done
			for t in GnomeBG GnomeDesktop GnomeQR; do
				test -s "$ROOT/usr/lib/girepository-1.0/$t-4.0.typelib"
			done
			if ls "$ROOT"/usr/lib/libgnome-desktop-3.so* >/dev/null 2>&1; then
				exit 1
			fi
			readelf -d "$ROOT/usr/lib/libgnome-desktop-4.so.2" | grep -q 'libseccomp'
		]],
		dev = [[
			test -f "$ROOT/usr/include/gnome-desktop-4.0/libgnome-desktop/gnome-wall-clock.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion gnome-desktop-4)" = "$VER"
			test -s "$ROOT/usr/share/gir-1.0/GnomeDesktop-4.0.gir"
		]],
		docs = [[test -d "$ROOT/usr/share/gtk-doc/html"]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end

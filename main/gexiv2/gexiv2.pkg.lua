local version = ZOI.VERSION or "0.16.2"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file
-- (sha512). GNOME publishes no signature for it (Arch Linux builds the git
-- tag signed by Jens Georg, which needs a checkout).
local sha512 =
	"1987b96199979ee20bf8e7a7aaf57f929409dc97ebd217bfceedf5254e22d2860c0fa94c64dcc70b2e538747c7351d6bd08d2ae1da06cbf36007b1fda7bc89ec"
local series = version:match("^(%d+%.%d+)")

-- GObject wrapper around Exiv2, as Arch Linux builds it (introspection
-- data, the Vala API, the API reference with gi-docgen, the PyGObject
-- overrides and upstream's tests, the Python ones included). Used by both
-- desktops (Shotwell, GIMP, tracker/localsearch, digiKam-free KDE tools),
-- so it lives in main. Split into main (the library, typelib and the
-- Python overrides, which Arch Linux splits into gexiv2-common only to
-- share them with its libgexiv2 0.14), dev (headers, .so link, pkg-config
-- file, GIR and vapi) and docs (Arch's gexiv2-docs).

metadata({
	name = "gexiv2",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "GObject-based wrapper around the Exiv2 library",
	website = "https://gitlab.gnome.org/GNOME/gexiv2",
	git = "https://gitlab.gnome.org/GNOME/gexiv2",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Jens Georg and the gexiv2 contributors",
		website = "https://gitlab.gnome.org/GNOME/gexiv2",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libgexiv2-0.16.so" },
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
			libs = { "libgexiv2-0.16.so.4" },
			hints = { dnf = "libgexiv2", pacman = "gexiv2" },
		},
	},
	tags = { "c++", "library", "image", "metadata", "glib", "gnome" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/gexiv2/" .. series .. "/gexiv2-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/gexiv2/" .. series .. "/gexiv2-" .. version .. ".tar.xz",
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
					"zoi:@core/gi-docgen",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/vala",
					"zoi:@main/exiv2:dev",
					-- The overrides (installed into PyGObject's gi.overrides)
					-- and their tests.
					"zoi:@main/python/pygobject",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@main/exiv2",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/exiv2:dev",
					"zoi:@main/gexiv2",
				},
			},
			docs = {},
		},
	},
})

local src = "gexiv2-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libgexiv2-0.16.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
	"usr/share/vala",
}

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Dgtk_doc=true",
			"-Dtests=true",
			"-Dpython3=true",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.remove(dev_files)
		files.remove({ "usr/share/doc" })
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "docs" then
		files.keep({ "usr/share/doc" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			meson test -C build --print-errorlogs
			test -e "$ROOT/usr/lib/libgexiv2-0.16.so.4"
			test -s "$ROOT/usr/lib/girepository-1.0/GExiv2-0.16.typelib"
			ls "$ROOT"/usr/lib/python3*/site-packages/gi/overrides/GExiv2.py >/dev/null
		]],
		dev = [[
			test -f "$ROOT/usr/include/gexiv2-0.16/gexiv2/gexiv2.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" gexiv2-0.16
			test -s "$ROOT/usr/share/gir-1.0/GExiv2-0.16.gir"
			ls "$ROOT"/usr/share/vala/vapi/gexiv2-0.16.vapi >/dev/null
		]],
		docs = [[ls "$ROOT"/usr/share/doc/gexiv2-0.16/reference/GExiv2/index.html >/dev/null]],
	}
	if checks[sub] then
		sh.run(checks[sub])
	end
	return true
end

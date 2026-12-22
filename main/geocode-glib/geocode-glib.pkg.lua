local version = ZOI.VERSION or "3.26.4"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Alpine Linux's APKBUILD and
-- Fedora's sources file (sha512). GNOME publishes no signatures for it
-- (Arch Linux builds the git tag).
local sha512 =
	"998c2f02a8d3d34a8b6a4b031da2e7c28df27014bcf58f3374fbc0c829fff6257c2622fd9bf331e05b85fbc761c64554fb77ce2d986e0f8b59b17aa486f9f609"
local series = version:match("^(%d+%.%d+)")

-- Geocoding and reverse geocoding for GLib (Nominatim), as Arch Linux
-- builds it: the libsoup 3 variant only (libgeocode-glib-2), with GObject
-- introspection data and the gtk-doc reference, without installed tests.
-- Split into:
--   main: libgeocode-glib-2.so.0, its typelib and icons
--   dev:  its headers, libgeocode-glib-2.so, pkg-config file and GIR
--   docs: the API reference (Arch's geocode-glib-docs)
-- Upstream's tests are not run: they compare formatted output in several
-- locales, which Zoidberg's glibc does not generate by default (Arch
-- Linux's check needs glibc-locales).

metadata({
	name = "geocode-glib",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Helper library for geocoding services",
	website = "https://gitlab.gnome.org/GNOME/geocode-glib",
	git = "https://gitlab.gnome.org/GNOME/geocode-glib",
	license = "LGPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Bastien Nocera, Zeeshan Ali and the geocode-glib contributors",
		website = "https://gitlab.gnome.org/GNOME/geocode-glib",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libgeocode-glib-2.so" },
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
			libs = { "libgeocode-glib-2.so.0" },
			hints = { dnf = "geocode-glib", pacman = "geocode-glib", apt = "libgeocode-glib-2-0" },
		},
	},
	tags = { "c", "library", "glib", "gnome", "geolocation" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/geocode-glib/" .. series .. "/geocode-glib-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/geocode-glib/" .. series .. "/geocode-glib-" .. version .. ".tar.xz",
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
					"zoi:@core/json-glib:dev",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@main/libsoup3:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/hicolor-icon-theme",
					"zoi:@core/json-glib",
					"zoi:@main/libsoup3",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@core/json-glib:dev",
					"zoi:@main/geocode-glib",
				},
			},
			docs = {},
		},
	},
})

local src = "geocode-glib-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libgeocode-glib-2.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
}
local docs_files = { "usr/share/gtk-doc" }

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Denable-installed-tests=false",
			"-Denable-introspection=true",
			"-Denable-gtk-doc=true",
			"-Dsoup2=false",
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

	zlicense(src .. "/COPYING.LIB")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			test -e "$ROOT/usr/lib/libgeocode-glib-2.so.0"
			readelf -d "$ROOT/usr/lib/libgeocode-glib-2.so.0" | grep -q 'libsoup-3.0'
			test -s "$ROOT/usr/lib/girepository-1.0/GeocodeGlib-2.0.typelib"
			test -d "$ROOT/usr/share/icons/hicolor"
		]],
		dev = [[
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" geocode-glib-2.0
			test -s "$ROOT/usr/share/gir-1.0/GeocodeGlib-2.0.gir"
		]],
		docs = [[test -d "$ROOT/usr/share/gtk-doc/html"]],
	}
	sh.run(checks[sub])
	return true
end

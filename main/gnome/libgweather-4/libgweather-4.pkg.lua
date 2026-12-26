local version = ZOI.VERSION or "4.6.0"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file (sha512),
-- and its sha256 GNOME's own checksum file. GNOME publishes no signature
-- for the tarball (Arch Linux builds the signed git tag, which needs a
-- checkout).
local sha512 =
	"1ca6ffe7cc8b6cf98b39137a7bf50c3e065def32c31ba40431b82020fc8f62da5e9903a27c850d234760581430bccc0eeb9c74b495e7c7f3312252c31cbbb8d6"
local series = version:match("^(%d+%.%d+)")

-- Locations, time zones and weather lookups (GNOME Weather, Clocks, the
-- shell's weather, evolution-data-server's weather calendars), built as
-- Arch Linux's libgweather-4: the locations database of
-- @main/gnome/gweather-locations, geocoding with geocode-glib, downloads
-- with libsoup 3, introspection data, the Vala API and the API reference
-- (gi-docgen); upstream's tests run in test() as Arch runs them.
-- Split into main (the library, typelib, GSettings schema and
-- translations), dev (headers, .so link, pkg-config file, GIR and vapi) and
-- docs (Arch's libgweather-4-docs).

metadata({
	name = "libgweather-4",
	repo = "main/gnome",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Location and time zone database and weather lookup library",
	website = "https://gitlab.gnome.org/GNOME/libgweather",
	git = "https://gitlab.gnome.org/GNOME/libgweather",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Emmanuele Bassi and the libgweather contributors",
		website = "https://gitlab.gnome.org/GNOME/libgweather",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libgweather-4.so" },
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
			libs = { "libgweather-4.so.0" },
			hints = { dnf = "libgweather", pacman = "libgweather-4", apt = "libgweather-4-0t64" },
		},
	},
	tags = { "c", "library", "weather", "timezone", "gnome" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/libgweather/" .. series .. "/libgweather-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/libgweather/" .. series .. "/libgweather-" .. version .. ".tar.xz",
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
					"zoi:@core/gi-docgen",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/json-glib:dev",
					"zoi:@core/libxml2",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/vala",
					"zoi:@main/geocode-glib:dev",
					"zoi:@main/gnome/gweather-locations",
					"zoi:@main/libsoup3:dev",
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
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/json-glib",
					"zoi:@core/libxml2",
					"zoi:@main/dconf",
					"zoi:@main/geocode-glib",
					"zoi:@main/gnome/gweather-locations",
					"zoi:@main/libsoup3",
				},
			},
			dev = {
				required = {
					-- its .pc file requires theirs
					"zoi:@core/glib2:devel",
					"zoi:@core/json-glib:dev",
					"zoi:@core/libxml2",
					"zoi:@main/geocode-glib:dev",
					"zoi:@main/gnome/libgweather-4",
					"zoi:@main/libsoup3:dev",
				},
			},
			docs = {},
		},
	},
})

local src = "libgweather-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libgweather-4.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
	"usr/share/vala",
}

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Dgtk_doc=true", "-Dtests=true" })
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
		-- Upstream's tests (the location database, time zones) but the one
		-- that needs the network; then the staged library.
		main = [[
			# metar compares the stations with a list it downloads, which changes.
			meson test -C build --print-errorlogs --exclude metar
			test -e "$ROOT/usr/lib/libgweather-4.so.0"
			test -s "$ROOT/usr/lib/girepository-1.0/GWeather-4.0.typelib"
			test -f "$ROOT/usr/share/glib-2.0/schemas/org.gnome.GWeather4.gschema.xml"
		]],
		dev = [[
			test -f "$ROOT/usr/include/libgweather-4.0/libgweather/gweather.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion gweather4)" = "$VER"
			test -s "$ROOT/usr/share/gir-1.0/GWeather-4.0.gir"
		]],
		docs = [[ls "$ROOT"/usr/share/doc/*/index.html >/dev/null]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end

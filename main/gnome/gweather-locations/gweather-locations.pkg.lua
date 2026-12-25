local version = ZOI.VERSION or "2026.2"
local meson = REQUIRE("meson")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file (sha512),
-- and its sha256 GNOME's own checksum file. GNOME publishes no signature
-- for it (Arch Linux builds the git tag, unsigned).
local sha512 =
	"88ec27c27efb69df3668f8b2dd774ac0d8bbe3fc75cf9089c8f64f00bf839c1f8aac04b644075bc4b51ce61b8f62b1bd24a466a82887538f743807e79309c804"
local year = version:match("^(%d+)")

-- The world locations database of libgweather (cities, weather stations,
-- time zones): Locations.xml, its DTD, the compiled GVariant database
-- (Locations.bin, built with PyGObject) and translations, built as Arch
-- Linux's gweather-locations, with Arch's fix to pass the full path of
-- Locations.xml to the generator. Upstream's tests (xmllint validation)
-- run in test() as Arch runs them.

metadata({
	name = "gweather-locations",
	repo = "main/gnome",
	version = version,
	revision = "1",
	description = "Location and time zone database for libgweather",
	website = "https://gitlab.gnome.org/GNOME/gweather-locations",
	git = "https://gitlab.gnome.org/GNOME/gweather-locations",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The GNOME Project",
		website = "https://gitlab.gnome.org/GNOME/gweather-locations",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		files = { "/usr/share/gweather-locations/Locations.xml" },
		hints = { dnf = "gweather-locations", pacman = "gweather-locations" },
	},
	tags = { "data", "weather", "timezone", "gnome" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/gweather-locations/"
					.. year
					.. "/gweather-locations-"
					.. version
					.. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/gweather-locations/"
					.. year
					.. "/gweather-locations-"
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
					"zoi:@core/gettext",
					"zoi:@core/libxml2",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/python",
					-- The compiled database is written with GLib's GVariant.
					"zoi:@main/python/pygobject",
				},
			},
		},
	},
})

local src = "gweather-locations-" .. version

function prepare()
	-- As Arch Linux: the full path of Locations.xml for the generator.
	sh.run(
		[[sed -i "s|'Locations\.xml',|meson.current_source_dir() / 'Locations.xml',|" "$SRC/data/meson.build"]],
		{ SRC = src }
	)
end

function build()
	meson.setup(src, "build")
	meson.compile("build")
end

function package()
	sh.run([[meson install -C build --no-rebuild --destdir "$ROOT"]])
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests, as Arch Linux runs them; then the staged database
	-- files and pkg-config file.
	meson.test("build", { "--no-rebuild" })
	sh.run([[
		d="$ROOT/usr/share/gweather-locations"
		grep -q '<gweather' "$d/Locations.xml"
		test -f "$d/locations.dtd"
		test -s "$ROOT/usr/lib/gweather-locations/Locations.bin"
		pkg-config --with-path="$ROOT/usr/share/pkgconfig" --modversion gweather-locations | grep -qxF "$VER"
	]], { VER = version })
	return true
end

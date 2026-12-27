local version = ZOI.VERSION or "51.3"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file (sha512),
-- and its sha256 GNOME's own checksum file. GNOME publishes no signature for
-- it (Arch Linux builds the git tag signed by Marcus Lundblad, which needs a
-- checkout).
local sha512 =
	"01f3f17c1d701e4ed5fe0c3ba72460a45581f3ff4261afbb0129fd143e42c3d392457659e45d6fed47878ae42a1c281a976b63d2be30a7c4b261018a772fa597"
local series = version:match("^(%d+)")

-- GNOME Maps, as Arch Linux builds gnome-maps: a GJS application on
-- libshumate (vector and raster tiles), GeoClue, geocode-glib, libgweather,
-- librest (OpenStreetMap editing), libportal, with the GNOME Shell search
-- provider.

local sources = {
	{
		url = {
			"https://download.gnome.org/sources/gnome-maps/" .. series .. "/gnome-maps-" .. version .. ".tar.xz",
			"https://ftp.gnome.org/pub/GNOME/sources/gnome-maps/" .. series .. "/gnome-maps-" .. version .. ".tar.xz",
		},
		sha512 = sha512,
	},
}

metadata({
	name = "gnome-maps",
	repo = "main/gnome",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A simple GNOME maps application",
	website = "https://apps.gnome.org/Maps/",
	git = "https://gitlab.gnome.org/GNOME/gnome-maps",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Marcus Lundblad, James Westman and the GNOME Maps contributors",
		website = "https://gitlab.gnome.org/GNOME/gnome-maps",
	},
	bins = { "gnome-maps" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "gnome-maps", pacman = "gnome-maps", apt = "gnome-maps" },
	},
	tags = { "javascript", "gjs", "gtk", "maps", "desktop", "gnome" },
	sources = sources,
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
					"zoi:@core/itstool",
					"zoi:@core/json-glib:dev",
					-- the Secret typelib, which upstream's tests load with the app
					"zoi:@core/libsecret",
					"zoi:@core/libxml2",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/sqlite",
					"zoi:@main/appstream",
					"zoi:@main/desktop-file-utils",
					"zoi:@main/geoclue:dev",
					"zoi:@main/geocode-glib:dev",
					"zoi:@main/gnome/blueprint-compiler",
					"zoi:@main/gnome/gjs",
					"zoi:@main/gnome/gjs:dev",
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/gnome/libadwaita:dev",
					"zoi:@main/gnome/libgweather-4:dev",
					"zoi:@main/gnome/librest:dev",
					"zoi:@main/gnome/libshumate:dev",
					"zoi:@main/libportal:dev",
					"zoi:@main/librsvg:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/hicolor-icon-theme",
			"zoi:@main/dconf",
			"zoi:@main/gnome/gtk4",
			"zoi:@main/gnome/libadwaita",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/json-glib",
			"zoi:@core/libsecret",
			"zoi:@core/libxml2",
			"zoi:@core/sqlite",
			"zoi:@main/cairo",
			"zoi:@main/geoclue",
			"zoi:@main/geocode-glib",
			"zoi:@main/gnome/gjs",
			"zoi:@main/gnome/libgweather-4",
			"zoi:@main/gnome/librest",
			"zoi:@main/gnome/libshumate",
			"zoi:@main/libportal",
			"zoi:@main/libportal:gtk4",
			"zoi:@main/librsvg",
			"zoi:@main/pango",
		},
	},
})

local src = "gnome-maps-" .. version

function build()
	once.run("built", function()
		meson.setup(src, "build", {})
		meson.compile("build")
	end)
end

function package()
	meson.install("build")
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests (as Arch Linux's check(): the JavaScript unit tests run
	-- with gjs, and the desktop entry and AppStream checks), then the staged
	-- files.
	meson.test("build")
	sh.run(
		[[
		# A link to its absolute path, not there yet.
		test -L "$ROOT/usr/bin/gnome-maps"
		ls "$ROOT"/usr/share/*/org.gnome.Maps >/dev/null
		ls "$ROOT"/usr/share/*/org.gnome.Maps.*.gresource >/dev/null
		test -f "$ROOT/usr/share/applications/org.gnome.Maps.desktop"
		test -f "$ROOT/usr/share/metainfo/org.gnome.Maps.metainfo.xml"
	]]
	)
	return true
end

local version = ZOI.VERSION or "51.0"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file (sha512),
-- and its sha256 GNOME's own checksum file. GNOME publishes no signature for
-- it (Arch Linux builds the git tag, unsigned).
local sha512 =
	"963af7cca4c13156529b41e96aabe3f695f101687ea155b00b27ec7b2c1f152800689f9b109d69adef828d5173c1a632cf1d726ba250fd91febfe121ebf9c419"
local series = version:match("^(%d+)")
-- Arch Linux's patches: search provider fixes and manual weather location
-- (from upstream merge requests), and libical 4 support.
local patches = {
	"gnome-calendar-timeline-search.patch",
	"gnome-calendar-search-provider.patch",
	"gnome-calendar-weather-location.patch",
	"0001-Support-libical-4.0.0.patch",
}

-- GNOME Calendar, as Arch Linux builds gnome-calendar: events from
-- Evolution Data Server (local, CalDAV and online accounts), libical,
-- weather forecasts with libgweather and GeoClue, the GNOME Shell search
-- provider, and Arch Linux's four patches (search provider fixes, manual
-- weather location, libical 4.0).

local sources = {
	{
		url = {
			"https://download.gnome.org/sources/gnome-calendar/" .. series .. "/gnome-calendar-" .. version .. ".tar.xz",
			"https://ftp.gnome.org/pub/GNOME/sources/gnome-calendar/" .. series .. "/gnome-calendar-" .. version .. ".tar.xz",
		},
		sha512 = sha512,
	},
}
for _, p in ipairs(patches) do
	table.insert(sources, { path = "patches/" .. p })
end

metadata({
	name = "gnome-calendar",
	repo = "main/gnome",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Calendar application",
	website = "https://apps.gnome.org/Calendar/",
	git = "https://gitlab.gnome.org/GNOME/gnome-calendar",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Georges Basile Stavracas Neto and the GNOME Calendar contributors",
		website = "https://gitlab.gnome.org/GNOME/gnome-calendar",
	},
	bins = { "gnome-calendar" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "gnome-calendar", pacman = "gnome-calendar", apt = "gnome-calendar" },
	},
	tags = { "c", "gtk", "calendar", "desktop", "gnome" },
	sources = sources,
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/fribidi:dev",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/libical:dev",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@main/appstream",
					"zoi:@main/desktop-file-utils",
					"zoi:@main/geoclue:dev",
					"zoi:@main/geocode-glib:dev",
					"zoi:@main/gnome/blueprint-compiler",
					"zoi:@main/gnome/evolution-data-server:dev",
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/gnome/libadwaita:dev",
					"zoi:@main/gnome/libgweather-4:dev",
					"zoi:@main/gsettings-desktop-schemas:dev",
					"zoi:@main/libsoup3:dev",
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
			"zoi:@core/fribidi",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/libical",
			"zoi:@main/geoclue",
			"zoi:@main/geocode-glib",
			"zoi:@main/gnome/evolution-data-server",
			"zoi:@main/gnome/evolution-data-server:ui4",
			"zoi:@main/gnome/libgweather-4",
			"zoi:@main/graphene",
			"zoi:@main/gsettings-desktop-schemas",
			"zoi:@main/libsoup3",
			"zoi:@main/pango",
		},
		optional = {
			-- Settings such as the 24-hour clock.
			"zoi:@main/xdg-desktop-portal",
		},
	},
})

local src = "gnome-calendar-" .. version

function prepare()
	once.run("prepared", function()
		for _, p in ipairs(patches) do
			sh.run([[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/$P"]], { SRC = src, P = p })
		end
	end)
end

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
	-- Upstream's tests (as Arch Linux's check(), which ignores their result:
	-- some need a session bus and Evolution Data Server running), then the
	-- staged files.
	sh.run(
		[[
		meson test -C build --print-errorlogs || true
		bin="$ROOT/usr/bin/gnome-calendar"
		test -x "$bin"
		readelf -d "$bin" | grep -q 'libecal-2.0'
		readelf -d "$bin" | grep -q 'libedataserverui4'
		readelf -d "$bin" | grep -q 'libgweather-4'
		test -f "$ROOT/usr/share/applications/org.gnome.Calendar.desktop"
		test -f "$ROOT/usr/share/gnome-shell/search-providers/org.gnome.Calendar.search-provider.ini"
		glib-compile-schemas --strict --dry-run "$ROOT/usr/share/glib-2.0/schemas"
	]]
	)
	return true
end

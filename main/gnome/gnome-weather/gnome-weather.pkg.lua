local version = ZOI.VERSION or "50.0"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file (sha512),
-- and its sha256 GNOME's own checksum file. GNOME publishes no signature for
-- it (Arch Linux builds the git tag, unsigned). The tarball carries the
-- gi-types submodule (TypeScript definitions for the GNOME libraries) that
-- Arch Linux checks out.
local sha512 =
	"8cc1662e6209b96d201b77cea45b98b21ea075ef80e0da7658061fde869f9cab8a8d653ec98b30f0de9e3ee38d090ebb300328e159bd31da0256df60c61b9b7d"
local series = version:match("^(%d+)")
-- Arch Linux's patches (from upstream merge requests), the last one upstream
-- commit acb2639a, which drops baseUrl from tsconfig.json (TypeScript 7
-- removed it) and makes the one import that relied on it relative.
local patches = {
	"0001-Allow-to-configure-automatic-location-setting.patch",
	"0002-Various-fixes-for-the-search-provider.patch",
	"0003-Raise-existing-window-instead-of-opening-new-one-on-.patch",
	"gnome-weather-fix-build.patch",
	"0004-Build-with-TypeScript-7.patch",
}

-- GNOME Weather, as Arch Linux builds gnome-weather: a GJS application
-- written in TypeScript (compiled at build time with TypeScript 7),
-- libgweather and GeoClue, the GNOME Shell search provider, with Arch Linux's
-- four patches (automatic location setting, search provider fixes, raise the
-- existing window, and the tsconfig.json fix without "baseUrl" that
-- TypeScript 7 needs).

local sources = {
	{
		url = {
			"https://download.gnome.org/sources/gnome-weather/" .. series .. "/gnome-weather-" .. version .. ".tar.xz",
			"https://ftp.gnome.org/pub/GNOME/sources/gnome-weather/" .. series .. "/gnome-weather-" .. version .. ".tar.xz",
		},
		sha512 = sha512,
	},
}
for _, p in ipairs(patches) do
	table.insert(sources, { path = "patches/" .. p })
end

metadata({
	name = "gnome-weather",
	repo = "main/gnome",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Access current weather conditions and forecasts",
	website = "https://apps.gnome.org/Weather/",
	git = "https://gitlab.gnome.org/GNOME/gnome-weather",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Giovanni Campagna and the GNOME Weather contributors",
		website = "https://gitlab.gnome.org/GNOME/gnome-weather",
	},
	bins = { "gnome-weather" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "gnome-weather", pacman = "gnome-weather", apt = "gnome-weather" },
	},
	tags = { "typescript", "gjs", "gtk", "weather", "desktop", "gnome" },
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
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@main/appstream",
					"zoi:@main/desktop-file-utils",
					"zoi:@main/geoclue:dev",
					"zoi:@main/gnome/gjs",
					"zoi:@main/gnome/gjs:dev",
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/gnome/libadwaita:dev",
					"zoi:@main/gnome/libgweather-4:dev",
					"zoi:@main/typescript",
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
			"zoi:@main/geoclue",
			"zoi:@main/gnome/gjs",
			"zoi:@main/gnome/libgweather-4",
		},
	},
})

local src = "gnome-weather-" .. version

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
	zlicense(src .. "/COPYING.md")
end

function test()
	-- Upstream's tests (as Arch Linux's check(): the desktop entry, AppStream
	-- and schema checks), then the staged files.
	meson.test("build")
	sh.run(
		[[
		# A link to its absolute path, not there yet.
		test -L "$ROOT/usr/bin/gnome-weather"
		test -f "$ROOT/usr/share/org.gnome.Weather/org.gnome.Weather"
		ls "$ROOT"/usr/share/org.gnome.Weather/*.gresource >/dev/null
		test -f "$ROOT/usr/share/applications/org.gnome.Weather.desktop"
		test -f "$ROOT/usr/share/gnome-shell/search-providers/org.gnome.Weather.search-provider.ini"
	]]
	)
	return true
end

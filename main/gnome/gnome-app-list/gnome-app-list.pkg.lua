local version = ZOI.VERSION or "2026.08"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file
-- (sha512). GNOME publishes no signature for it (Arch Linux builds the git
-- tag, unsigned).
local sha512 = "b8f6a60724eec38441b606ed82a644d6107b28469afeb5ce44d09c1e8a996ee4977e2741802c80a450f38a7b8cf6aa41138d8d15e3f532dbc29f783230784a5d"
local year = version:match("^(%d+)")

-- GNOME's curated application recommendations, as Arch Linux builds them:
-- an AppStream catalog (org.gnome.App-list.xml in usr/share/swcatalog)
-- GNOME Software reads for its featured and editor's choice apps.
-- Upstream's tests (xmllint) run in test().

metadata({
	name = "gnome-app-list",
	repo = "main/gnome",
	version = version,
	revision = "1",
	description = "Provides app recommendation data for the GNOME project",
	website = "https://gitlab.gnome.org/GNOME/gnome-app-list",
	git = "https://gitlab.gnome.org/GNOME/gnome-app-list",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The GNOME Project",
		website = "https://gitlab.gnome.org/GNOME/gnome-app-list",
	},
	bins = {},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "gnome-app-list", pacman = "gnome-app-list" },
	},
	tags = { "gnome", "appstream", "data" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/gnome-app-list/"
					.. year
					.. "/gnome-app-list-"
					.. version
					.. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/gnome-app-list/"
					.. year
					.. "/gnome-app-list-"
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
					"zoi:@core/libxml2",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/python",
				},
			},
		},
	},
})

local src = "gnome-app-list-" .. version

function build()
	once.run("built", function()
		meson.setup(src, "build", {})
		meson.compile("build")
	end)
end

function package()
	meson.install("build")
	zlicense(src .. "/LICENSES/LGPL-2.1-or-later.txt")
end

function test()
	-- Upstream's tests, then the staged catalog.
	sh.run([[
		meson test -C build --print-errorlogs
		xmllint --noout "$ROOT/usr/share/swcatalog/xml/org.gnome.App-list.xml"
	]])
	return true
end

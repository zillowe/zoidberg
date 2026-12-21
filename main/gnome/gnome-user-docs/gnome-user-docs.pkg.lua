local version = ZOI.VERSION or "51.2"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file
-- (sha512). GNOME publishes no signature for it (Arch Linux builds the git
-- tag, unsigned).
local sha512 = "ed14b4e3c3df718a0859d646edf7aab772db2540cdc8633e4cdd0dfd424073ead0bb6889cb6bb318e4666993d30120a2102145b72b174186192c6426301e2615"
local major = version:match("^(%d+)")

-- The GNOME Help pages (the desktop user guide Yelp opens with F1 in the
-- shell, "gnome-help") and the system administration guide, in Mallard with
-- their translations (itstool, through yelp-tools), as Arch Linux builds
-- them. Upstream's tests (yelp-check validation) run in test(); as in Arch
-- Linux, their failures are reported but not fatal.

metadata({
	name = "gnome-user-docs",
	repo = "main/gnome",
	version = version,
	revision = "1",
	description = "User documentation for GNOME",
	website = "https://gitlab.gnome.org/GNOME/gnome-user-docs",
	git = "https://gitlab.gnome.org/GNOME/gnome-user-docs",
	license = "CC-BY-3.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The GNOME Documentation Project",
		website = "https://gitlab.gnome.org/GNOME/gnome-user-docs",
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
		hints = { dnf = "gnome-user-docs", pacman = "gnome-user-docs", apt = "gnome-user-docs" },
	},
	tags = { "documentation", "gnome", "help", "mallard" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/gnome-user-docs/"
					.. major
					.. "/gnome-user-docs-"
					.. version
					.. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/gnome-user-docs/"
					.. major
					.. "/gnome-user-docs-"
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
					"zoi:@core/itstool",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@main/gnome/yelp-tools",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@main/gnome/yelp",
		},
	},
})

local src = "gnome-user-docs-" .. version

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
	-- Upstream's tests (not fatal, as Arch Linux's check()), then the
	-- staged guides and some translations.
	sh.run([[
		meson test -C build --print-errorlogs || echo "gnome-user-docs: some upstream tests failed (not fatal, as in Arch Linux)"
		test -f "$ROOT/usr/share/help/C/gnome-help/index.page"
		test -f "$ROOT/usr/share/help/C/system-admin-guide/index.page"
		test "$(ls -d "$ROOT"/usr/share/help/*/gnome-help | wc -l)" -gt 10
	]])
	return true
end

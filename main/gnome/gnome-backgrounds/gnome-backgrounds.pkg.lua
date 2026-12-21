local version = ZOI.VERSION or "51.0.1"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file
-- (sha512). GNOME publishes no signature for it (Arch Linux builds the git
-- tag, unsigned).
local sha512 = "7274b1f02f479d3f062d1c80b8692b7f93706ad5c0c4f89c6e392deb408f0d78bc9ce91d57889c7a0647bf5da6b809dc8ca2fdd56e52c34929afd86a9ba881cf"
local major = version:match("^(%d+)")

-- GNOME's default wallpapers, as Arch Linux packages them: the light and
-- dark background pairs (JPEG XL, PNG, SVG and WebP images; JPEG XL decoding
-- through glycin's libjxl loader), their GNOME Settings descriptions
-- (gnome-background-properties) and the translations.

metadata({
	name = "gnome-backgrounds",
	repo = "main/gnome",
	version = version,
	revision = "1",
	description = "Background images and data for GNOME",
	website = "https://gitlab.gnome.org/GNOME/gnome-backgrounds",
	git = "https://gitlab.gnome.org/GNOME/gnome-backgrounds",
	license = "CC-BY-SA-3.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Jakub Steiner and the GNOME Design Team",
		website = "https://gitlab.gnome.org/GNOME/gnome-backgrounds",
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
		hints = { dnf = "gnome-backgrounds", pacman = "gnome-backgrounds", apt = "gnome-backgrounds" },
	},
	tags = { "gnome", "wallpapers", "artwork" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/gnome-backgrounds/"
					.. major
					.. "/gnome-backgrounds-"
					.. version
					.. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/gnome-backgrounds/"
					.. major
					.. "/gnome-backgrounds-"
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
					"zoi:@core/meson",
					"zoi:@core/ninja",
				},
			},
		},
	},
	runtime = {
		required = {
			-- JPEG XL wallpapers (through glycin's loader).
			"zoi:@core/libjxl",
		},
	},
})

local src = "gnome-backgrounds-" .. version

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
	-- Every wallpaper a description names is staged.
	sh.run([[
		d="$ROOT/usr/share/gnome-background-properties"
		ls "$d"/*.xml >/dev/null
		grep -ho '/usr/share/backgrounds/gnome/[^<]*' "$d"/*.xml | sort -u | while read -r f; do
			test -s "$ROOT$f"
		done
	]])
	return true
end

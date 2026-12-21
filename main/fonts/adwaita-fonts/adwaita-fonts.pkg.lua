local version = ZOI.VERSION or "51.0"
local meson = REQUIRE("meson")
local sh = REQUIRE("sh")
-- Matches Fedora's sources file (SHA512) and the sha256 GNOME publishes
-- beside the tarball. GNOME does not sign it.
local sha512 =
	"43c48869594e14390e72d10f4b3a98510b369307cc5e546d5b2f89e48ceae340a5fa2cc1f6e0364307f3da8d735f101e879b9b44f55ff62a8927aa3f02dba4a0"
-- Releases live in a directory named after the major version.
local major = version:match("^(%d+)")

-- As Arch Linux builds it: Adwaita Sans and Adwaita Mono, GNOME's interface
-- and monospace fonts (derived from Inter and Iosevka), in
-- /usr/share/fonts/Adwaita. Upstream keeps the built fonts in its tree;
-- meson installs them.

metadata({
	name = "adwaita-fonts",
	repo = "main/fonts",
	version = version,
	revision = "1",
	description = "The typefaces for GNOME",
	website = "https://gitlab.gnome.org/GNOME/adwaita-fonts",
	git = "https://gitlab.gnome.org/GNOME/adwaita-fonts",
	license = "OFL-1.1",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The GNOME Project",
		website = "https://www.gnome.org/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		files = { "/usr/share/fonts/Adwaita/AdwaitaSans-Regular.ttf" },
		hints = { dnf = "adwaita-sans-fonts", pacman = "adwaita-fonts" },
	},
	tags = { "font", "truetype", "gnome" },
	sources = {
		{
			url = "https://download.gnome.org/sources/adwaita-fonts/" .. major .. "/adwaita-fonts-" .. version .. ".tar.xz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/meson",
					"zoi:@core/ninja",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/fontconfig",
		},
	},
})

local src = "adwaita-fonts-" .. version

function build()
	meson.setup(src, "build", {})
	meson.compile("build")
end

function package()
	meson.install("build")
	zlicense(src .. "/LICENSE")
end

function test()
	-- fontconfig reads the staged fonts.
	sh.run([[
		d="$ROOT/usr/share/fonts/Adwaita"
		fc-query -f '%{family[0]}\n' "$d/AdwaitaSans-Regular.ttf" | grep -qxF 'Adwaita Sans'
		fc-query -f '%{family[0]}\n' "$d/AdwaitaMono-Regular.ttf" | grep -qxF 'Adwaita Mono'
		test "$(ls "$d"/*.ttf | wc -l)" -eq 6
	]])
	return true
end

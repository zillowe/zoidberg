local version = ZOI.VERSION or "0.311"
local meson = REQUIRE("meson")
local sh = REQUIRE("sh")
-- Upstream's release tarball (with prebuilt fonts) from the project's
-- GitLab package registry; matches the sha256 upstream publishes beside it
-- (cantarell-fonts-0.311.tar.xz.sha256sum). Upstream does not sign it.
local sha256 = "706778e6f9468d534d7afe05e4f6e1586110395ef37d24df259746736fd6b702"

-- GNOME's interface font: the variable font in /usr/share/fonts/cantarell
-- and its AppStream metadata, as Arch Linux installs them. Arch Linux builds
-- the font from its sources with fontmake and otfautohint in a uv-managed
-- Python environment, which Zoidberg does not have; this installs the font
-- upstream built from the same sources and ships in the release tarball
-- (-Duseprebuilt=true; fonts are data).

metadata({
	name = "cantarell-fonts",
	repo = "main/fonts",
	version = version,
	revision = "1",
	description = "Humanist sans serif font",
	website = "https://gitlab.gnome.org/GNOME/cantarell-fonts",
	git = "https://gitlab.gnome.org/GNOME/cantarell-fonts",
	license = "OFL-1.1",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Dave Crossland, Nikolaus Waxweiler and the Cantarell contributors",
		website = "https://cantarell.gnome.org/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		files = { "/usr/share/fonts/cantarell/Cantarell-VF.otf" },
		hints = { dnf = "abattis-cantarell-vf-fonts", pacman = "cantarell-fonts" },
	},
	tags = { "font", "opentype", "gnome" },
	sources = {
		{
			url = "https://gitlab.gnome.org/api/v4/projects/GNOME%2Fcantarell-fonts/packages/generic/cantarell-fonts/"
				.. version
				.. "/cantarell-fonts-"
				.. version
				.. ".tar.xz",
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- msgfmt, for the translated AppStream metadata
					"zoi:@core/gettext",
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

local src = "cantarell-fonts-" .. version

function build()
	meson.setup(src, "build", { "-Duseprebuilt=true" })
	meson.compile("build")
end

function package()
	meson.install("build")
	zlicense(src .. "/COPYING")
end

function test()
	-- fontconfig reads the staged variable font, and the AppStream
	-- metadata is there.
	sh.run([[
		f="$ROOT/usr/share/fonts/cantarell/Cantarell-VF.otf"
		fc-query -f '%{family[0]}\n' "$f" | grep -qxF 'Cantarell'
		test -f "$ROOT/usr/share/metainfo/org.gnome.cantarell.metainfo.xml"
	]])
	return true
end

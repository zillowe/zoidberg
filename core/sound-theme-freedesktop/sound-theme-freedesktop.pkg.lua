local version = ZOI.VERSION or "0.8"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
-- Matches Arch Linux's sha512sums. Upstream does not sign the release.
local sha512 =
	"f08e0414443f3a47bc433a69a7226d2b9383bc7c64e0711e8a605bd761ac69ea052a6db7f0037d88fbf0900efddaae6466ca96391eb71295ee1d0edbd0364621"

-- As Arch Linux: the freedesktop.org default sound theme (event sounds such
-- as bell, message and device-added, in Ogg Vorbis) in
-- /usr/share/sounds/freedesktop, which libcanberra plays from. The
-- licenses of the individual sounds are listed in CREDITS.

metadata({
	name = "sound-theme-freedesktop",
	repo = "core",
	version = version,
	revision = "1",
	description = "Freedesktop sound theme",
	website = "https://freedesktop.org/wiki/Specifications/sound-theme-spec",
	git = "https://gitlab.freedesktop.org/xdg/xdg-sound-theme",
	-- As Arch Linux, from CREDITS.
	license = "GPL-2.0-only AND GPL-2.0-or-later AND LGPL-2.0-or-later AND CC-BY-SA-3.0 AND CC-BY-3.0 AND CC-BY-4.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The freedesktop.org contributors",
		website = "https://freedesktop.org/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "sound", "theme", "data", "freedesktop" },
	sources = {
		{
			url = "https://people.freedesktop.org/~mccann/dist/sound-theme-freedesktop-" .. version .. ".tar.bz2",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- the translated index.theme
					"zoi:@core/intltool",
					"zoi:@core/make",
				},
			},
		},
	},
})

local src = "sound-theme-freedesktop-" .. version

function build()
	autotools.configure(src, {})
	autotools.make(src)
end

function package()
	autotools.install(src)
	zlicense(src .. "/CREDITS")
end

function test()
	sh.run([[
		d="$ROOT/usr/share/sounds/freedesktop"
		grep -q '^\[Sound Theme\]' "$d/index.theme"
		test -f "$d/stereo/bell.oga"
		test -f "$d/stereo/message.oga"
	]])
	return true
end

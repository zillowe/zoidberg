local version = ZOI.VERSION or "0.18"
local meson = REQUIRE("meson")
local sh = REQUIRE("sh")
local sha512 =
	"07db44fb6bec797445740832fa2b3ba56f5f335834161a26a4e5f767a8c45c0885ef1189e887b56752bd20c4b1aac101c5d4a395df4177cd3817ee5105db0d37"
-- Release signing key (Matthias Klumpp), the one Arch Linux lists (Arch
-- builds the signed git tag; this is the signed release tarball).
local signing_key = "D33A3F0CA16B0ACC51A60738494C8A5FBF4DECEB"

-- As Arch Linux builds it, with meson's tests as Arch runs them.

metadata({
	name = "hicolor-icon-theme",
	repo = "core",
	version = version,
	revision = "2",
	description = "Freedesktop.org Hicolor icon theme",
	website = "https://gitlab.freedesktop.org/xdg/default-icon-theme",
	git = "https://gitlab.freedesktop.org/xdg/default-icon-theme",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "freedesktop.org",
		website = "https://www.freedesktop.org",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- Only the icon theme's directories: a host without it loses nothing a
	-- program needs to run, so every host counts as providing it.
	compat = {
		hints = { dnf = "hicolor-icon-theme", pacman = "hicolor-icon-theme" },
	},
	tags = { "data", "icons", "theme" },
	sources = {
		{
			url = "https://icon-theme.freedesktop.org/releases/hicolor-icon-theme-" .. version .. ".tar.xz",
			sha512 = sha512,
			sig = ".asc",
			keys = { signing_key },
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
})

local src = "hicolor-icon-theme-" .. version

function build()
	meson.setup(src, "build")
	meson.compile("build")
end

function package()
	-- index.theme and the empty size/context directories other packages
	-- install their icons into.
	meson.install("build")
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's meson tests, as Arch Linux runs them; then every
	-- directory index.theme lists is staged.
	meson.test("build")
	sh.run([[
		t="$ROOT/usr/share/icons/hicolor/index.theme"
		grep -q '^\[Icon Theme\]' "$t"
		dirs="$(sed -n 's/^Directories=//p' "$t" | tr ',' ' ')"
		test -n "$dirs"
		n=0
		for d in $dirs; do
			test -d "$ROOT/usr/share/icons/hicolor/$d"
			n=$((n + 1))
		done
		test "$n" -gt 100
	]])
	return true
end

local version = ZOI.VERSION or "3.003"
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag; matches Arch Linux's sha256sums.
-- Upstream publishes no signature.
local sha256 = "3c6f1a20e86744077e83c9bacf879a5b13f659f1c07e9c5c57d6efc3cbe66c07"

-- As Arch Linux packages it: the TrueType fonts upstream builds and keeps in
-- the release tree (build/ttf), and its fontconfig file in conf.avail, not
-- enabled (as Arch). Hack is KDE Plasma's default monospace font.

metadata({
	name = "ttf-hack",
	repo = "main/fonts",
	version = version,
	revision = "1",
	description = "Typeface designed for source code, based on Bitstream Vera Mono",
	website = "https://sourcefoundry.org/hack/",
	git = "https://github.com/source-foundry/Hack",
	-- As LICENSE.md states (Arch Linux has "custom"): the MIT license for
	-- Hack's work, the Bitstream Vera license for the Vera fonts it derives
	-- from; DejaVu's part is in the public domain.
	license = "MIT AND Bitstream-Vera",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Christopher Simpkins and the Source Foundry authors",
		website = "https://sourcefoundry.org/hack/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		files = { "/usr/share/fonts/TTF/Hack-Regular.ttf" },
		hints = { pacman = "ttf-hack" },
	},
	tags = { "font", "truetype", "monospace", "programming" },
	sources = {
		{
			url = "https://github.com/source-foundry/Hack/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "ttf-hack-" .. version .. ".tar.gz",
			sha256 = sha256,
		},
	},
})

dependencies({
	test = {
		required = {
			"zoi:@core/fontconfig",
		},
	},
})

local src = "Hack-" .. version

function package()
	sh.run(
		[[
		install -d "$ROOT/usr/share/fonts/TTF"
		install -m644 "$SRC"/build/ttf/Hack-*.ttf "$ROOT/usr/share/fonts/TTF/"
		install -Dm644 "$SRC/config/fontconfig/45-Hack.conf" "$ROOT/usr/share/fontconfig/conf.avail/45-Hack.conf"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/LICENSE.md", "LICENSE")
end

function test()
	-- fontconfig reads the four staged faces.
	sh.run([[
		d="$ROOT/usr/share/fonts/TTF"
		for s in Regular Bold Italic BoldItalic; do
			fc-query -f '%{family[0]}\n' "$d/Hack-$s.ttf" | grep -qxF 'Hack'
		done
		test -f "$ROOT/usr/share/fontconfig/conf.avail/45-Hack.conf"
	]])
	return true
end

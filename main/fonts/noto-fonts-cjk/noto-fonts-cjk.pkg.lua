local version = ZOI.VERSION or "2.004"
local sh = REQUIRE("sh")
-- Upstream's release archives of the OpenType collections, which hold the
-- files Arch Linux installs from its git checkout (*/OTC/*.ttc). Both match
-- Fedora's sources files (SHA512); upstream publishes no signature.
-- Noto Sans CJK (and Noto Sans Mono CJK), the release this package's version
-- follows:
local sans_sha512 =
	"3ab2f5f8a6437885ef5f1948aaa0fbbd4cbba2205c20869baaa680bb54641d32e38e7dce7eae07c3ebc1e3fcf7095fa5c23db557a473b4cf63efc7ac18a64b4a"
-- Noto Serif CJK, released on its own:
local serif_version = "2.003"
local serif_sha512 =
	"fbdf0fe7d9504ee9eb04f431b3192be9a3d1fea3e0e65b83d48eb9dd9ca0e8e924108640fb0ff9483b20cdc4ff767ec4f48eb56465488446086bbdd5f221b6ae"

-- As Arch Linux packages it: the Sans, Sans Mono and Serif CJK font
-- collections (every weight, all of Chinese, Japanese and Korean in each
-- file) in /usr/share/fonts/noto-cjk. The fonts are data, released by
-- upstream. fontconfig's 65-nonlatin.conf already prefers them for CJK text.

metadata({
	name = "noto-fonts-cjk",
	repo = "main/fonts",
	version = version,
	revision = "1",
	description = "Google Noto CJK fonts",
	website = "https://github.com/notofonts/noto-cjk",
	git = "https://github.com/notofonts/noto-cjk",
	license = "OFL-1.1",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Adobe and Google",
		website = "https://github.com/notofonts/noto-cjk",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		files = { "/usr/share/fonts/noto-cjk/NotoSansCJK-Regular.ttc" },
		hints = { dnf = "google-noto-sans-cjk-fonts", pacman = "noto-fonts-cjk" },
	},
	tags = { "font", "noto", "cjk", "chinese", "japanese", "korean" },
	sources = {
		{
			url = "https://github.com/googlefonts/noto-cjk/releases/download/Sans"
				.. version
				.. "/03_NotoSansCJK-OTC.zip",
			name = "NotoSansCJK-OTC-" .. version .. ".zip",
			sha512 = sans_sha512,
			extract = "sans",
		},
		{
			url = "https://github.com/googlefonts/noto-cjk/releases/download/Serif"
				.. serif_version
				.. "/04_NotoSerifCJKOTC.zip",
			name = "NotoSerifCJK-OTC-" .. serif_version .. ".zip",
			sha512 = serif_sha512,
			extract = "serif",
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

function package()
	sh.run([[
		install -d "$ROOT/usr/share/fonts/noto-cjk"
		find sans serif -name '*.ttc' -exec install -m644 -t "$ROOT/usr/share/fonts/noto-cjk" {} +
	]])
	-- The archives unpack without a top directory (as Fedora's %autosetup
	-- -c reads them); each carries the same LICENSE.
	zlicense("sans/LICENSE")
end

function test()
	-- The collections are there and fontconfig reads their faces.
	sh.run([[
		d="$ROOT/usr/share/fonts/noto-cjk"
		test -f "$d/NotoSansCJK-Regular.ttc"
		test -f "$d/NotoSerifCJK-Regular.ttc"
		fc-query -f '%{family}\n' "$d/NotoSansCJK-Regular.ttc" | grep -q 'Noto Sans CJK JP'
		fc-query -f '%{family}\n' "$d/NotoSansCJK-Regular.ttc" | grep -q 'Noto Sans Mono CJK'
		fc-query -f '%{family}\n' "$d/NotoSerifCJK-Regular.ttc" | grep -q 'Noto Serif CJK SC'
	]])
	return true
end

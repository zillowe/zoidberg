local version = ZOI.VERSION or "20260924"
local sh = REQUIRE("sh")
-- The release tag the files come from (vYYYY-MM-DD-unicodeNN_N).
local tag = "v2026-09-24-unicode18_0"
-- Matches Arch Linux's sha256sums (the font files and the license at this
-- tag). Upstream publishes no signature.
local emoji_sha256 = "15671215ab769fdc7162a045d56fd7d7e477c51b04e6b3c761d914d8fdd6cc44"
local emoji_3d_sha256 = "278e14dfc2c7f528f42a7e7d34eb1e302250d6b400e0fceb07a4ad2da72b617a"
local license_sha256 = "500bb1ccf43df7bbb522112f9133a52b16e1c35e809632f5d8609b179152de5b"

-- As Arch Linux packages it: upstream's released color emoji font files
-- (fonts are data; building them from the PNG sources needs nototools,
-- zopfli and pngquant, which Arch Linux does not do either), split as Arch
-- Linux splits it:
--   main: Noto Color Emoji (the flat 2D set, CBDT bitmaps)
--   3d:   Noto 3D emoji (noto-fonts-emoji-3d)
-- fontconfig's 45-generic.conf and 60-generic.conf already make Noto Color
-- Emoji the "emoji" family, preferred for emoji in any text, so no
-- configuration is added.

metadata({
	name = "noto-fonts-emoji",
	repo = "main/fonts",
	version = version,
	revision = "1",
	description = "Google Noto Color Emoji font",
	website = "https://fonts.google.com/noto/specimen/Noto+Color+Emoji",
	git = "https://github.com/googlefonts/noto-emoji",
	license = "OFL-1.1-no-RFN",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Google",
		website = "https://github.com/googlefonts/noto-emoji",
	},
	sub_packages = { "main", "3d" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		["3d"] = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	sub_compat = {
		main = {
			files = { "/usr/share/fonts/noto/NotoColorEmoji.ttf" },
			hints = { dnf = "google-noto-color-emoji-fonts", pacman = "noto-fonts-emoji" },
		},
		["3d"] = {
			hints = { pacman = "noto-fonts-emoji-3d" },
		},
	},
	tags = { "font", "noto", "emoji", "color" },
	sources = {
		{
			url = "https://github.com/googlefonts/noto-emoji/raw/refs/tags/" .. tag .. "/2D/fonts/NotoColorEmoji.ttf",
			sha256 = emoji_sha256,
		},
		{
			url = "https://github.com/googlefonts/noto-emoji/raw/refs/tags/" .. tag .. "/3D/fonts/Noto-3D-192.ttf",
			sha256 = emoji_3d_sha256,
		},
		{
			url = "https://github.com/googlefonts/noto-emoji/raw/refs/tags/" .. tag .. "/LICENSE",
			name = "noto-emoji-LICENSE",
			sha256 = license_sha256,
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

local font_of = {
	main = "NotoColorEmoji.ttf",
	["3d"] = "Noto-3D-192.ttf",
}

function package(args)
	local sub = (args and args.sub) or "main"

	sh.run([[install -Dm644 "$FONT" "$ROOT/usr/share/fonts/noto/$FONT"]], { FONT = font_of[sub] })
	zlicense("noto-emoji-LICENSE", "LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	-- fontconfig reads the staged font; the 2D font is a color font.
	sh.run(
		[[
		f="$ROOT/usr/share/fonts/noto/$FONT"
		test -s "$f"
		fc-query -f '%{family[0]}\n' "$f" | grep -q 'Noto'
		if [ "$SUB" = main ]; then
			fc-query -f '%{family[0]}\n' "$f" | grep -qxF 'Noto Color Emoji'
			fc-query "$f" | grep -q 'color: True'
		fi
	]],
		{ FONT = font_of[sub], SUB = sub }
	)
	return true
end

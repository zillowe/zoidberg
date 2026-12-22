local version = ZOI.VERSION or "3.5.1"
local sh = REQUIRE("sh")
-- Upstream's NerdFontsSymbolsOnly.zip release asset. The sha512 is Gentoo's
-- Manifest's for it (media-fonts/symbols-nerd-font); the sha256 is the one
-- upstream publishes in the release's SHA-256.txt. Both are checked.
-- Upstream does not sign it. (Arch Linux fetches the same files from the
-- tag's tree, with b2sums only.)
local sha512 =
	"2679145729ef08fd3377d8c3ee787e4591559dbae409f1c6a332d527082f129b0aff8cff7df6538c1f1a58dc68174d54a5d180fd7f2bd83dd7ec7da3a0144d8e"
local sha256 = "fdca3682534f6f65e1ccb2345b0362ccf67d9b8eca7c8025330946e93e2473bc"

-- The Nerd Fonts symbols-only fonts (the icon glyphs without a text font),
-- packaged as Arch Linux's ttf-nerd-fonts-symbols: the proportional and the
-- monospace font upstream builds, and its fontconfig file in conf.avail
-- (not enabled, as Arch), which maps the icon code points to them. kitty
-- bundles Symbols Nerd Font Mono at build time.
-- Split as Arch Linux: main (Symbols Nerd Font), mono (Symbols Nerd Font
-- Mono) and common (the fontconfig file), which both need.

metadata({
	name = "ttf-nerd-fonts-symbols",
	repo = "main/fonts",
	version = version,
	revision = "1",
	description = "High number of extra glyphs from popular 'iconic fonts'",
	website = "https://www.nerdfonts.com/",
	git = "https://github.com/ryanoasis/nerd-fonts",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Ryan L McIntyre and the Nerd Fonts contributors",
		website = "https://github.com/ryanoasis/nerd-fonts",
	},
	-- main: SymbolsNerdFont-Regular.ttf
	-- mono: SymbolsNerdFontMono-Regular.ttf
	-- common: 10-nerd-font-symbols.conf
	sub_packages = { "main", "mono", "common" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		mono = {},
		common = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	sub_compat = {
		main = {
			files = { "/usr/share/fonts/TTF/SymbolsNerdFont-Regular.ttf" },
			hints = { pacman = "ttf-nerd-fonts-symbols" },
		},
		mono = {
			files = { "/usr/share/fonts/TTF/SymbolsNerdFontMono-Regular.ttf" },
			hints = { pacman = "ttf-nerd-fonts-symbols-mono" },
		},
	},
	tags = { "font", "truetype", "icons", "symbols" },
	sources = {
		{
			url = "https://github.com/ryanoasis/nerd-fonts/releases/download/v"
				.. version
				.. "/NerdFontsSymbolsOnly.zip",
			name = "NerdFontsSymbolsOnly-" .. version .. ".zip",
			sha512 = sha512,
			sha256 = sha256,
			-- The zip has no top-level directory.
			extract = "nerd-fonts",
		},
	},
})

dependencies({
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@main/fonts/ttf-nerd-fonts-symbols:common",
				},
			},
			mono = {
				required = {
					"zoi:@main/fonts/ttf-nerd-fonts-symbols:common",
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

-- The font file each font sub-package installs.
local font_files = {
	main = "SymbolsNerdFont-Regular.ttf",
	mono = "SymbolsNerdFontMono-Regular.ttf",
}

function package(args)
	local sub = (args and args.sub) or "main"
	if sub == "common" then
		sh.run([[install -Dm644 nerd-fonts/10-nerd-font-symbols.conf \
			"$ROOT/usr/share/fontconfig/conf.avail/10-nerd-font-symbols.conf"]])
	else
		sh.run(
			[[install -Dm644 "nerd-fonts/$FONT" "$ROOT/usr/share/fonts/TTF/$FONT"]],
			{ FONT = font_files[sub] }
		)
	end
	zlicense("nerd-fonts/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- fontconfig reads the staged faces, under the PostScript names
		-- kitty looks them up by.
		main = [[fc-query -f '%{postscriptname}\n' "$ROOT/usr/share/fonts/TTF/SymbolsNerdFont-Regular.ttf" | grep -qxF SymbolsNF]],
		mono = [[fc-query -f '%{postscriptname}\n' "$ROOT/usr/share/fonts/TTF/SymbolsNerdFontMono-Regular.ttf" | grep -qxF SymbolsNFM]],
		common = [[grep -q 'Symbols Nerd Font' "$ROOT/usr/share/fontconfig/conf.avail/10-nerd-font-symbols.conf"]],
	}
	sh.run(checks[sub])
	return true
end

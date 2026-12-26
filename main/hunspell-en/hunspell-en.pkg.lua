local version = ZOI.VERSION or "2026.02.25"
local sh = REQUIRE("sh")
-- SCOWL's "large" Hunspell dictionaries, as Arch Linux packages them;
-- the hashes match Arch Linux's sha512sums. Upstream publishes no
-- signature.
local sha512 = {
	en_US = "0ac1f37428e33a7c13fc1db6e5e440f50303c4e972d29fe1dda12b87430ff061c16add6cdbe174962d75130c9b7bca9755b288cf4a1b1a47db3a0be6ca8073e0",
	en_AU = "2f039ec9cad569e1be56ffeed9d52c6be11b1ec2dc52ba89f94e915367ecbb978aea16aa8727871931ee854986aa051b0dc17d42ecb4bf5eeee594e76f405117",
	en_CA = "9e2a16235e0e2262e0d816fdf693251b2d85162be2a838e1041ec8d4e236aa036f82258d9f08fe1bff90c1deb5aec4fbfc654e877ce5412080b45d6953f424c0",
	en_GB = "d7b0cfcdfdceefe0a53b797bacf9c18bcb5806f871d635228501494372ade656fa453db11a27ec5b07f6c3bb53a4c090ea320a3e2eb9dc98fb87315115222ebb",
}

-- English spell checking dictionaries for Hunspell (LibreOffice, Sonnet
-- in KDE, Enchant in GNOME, Firefox), built and split as Arch Linux's
-- hunspell-en: each dictionary in /usr/share/hunspell with its locale
-- aliases, linked into /usr/share/myspell/dicts, and converted to Qt
-- WebEngine's .bdic format (qwebengine_convert_dict, as Arch) for Qt
-- WebEngine browsers, in /usr/share/qt6/qtwebengine_dictionaries (linked
-- from /usr/share/qt/qtwebengine_dictionaries).
--
--   main:  US English (Arch's hunspell-en_us)
--   en_gb: British English, also for the other Commonwealth locales
--   en_ca: Canadian English
--   en_au: Australian English

-- The dictionary of each sub-package, and the locales linked to it (Arch
-- Linux's lists).
local dicts = {
	main = { lang = "en_US", aliases = { "en_US" } },
	en_gb = {
		lang = "en_GB",
		aliases = {
			"en_AG",
			"en_BS",
			"en_BW",
			"en_BZ",
			"en_DK",
			"en_GB",
			"en_GH",
			"en_HK",
			"en_IE",
			"en_IN",
			"en_JM",
			"en_NA",
			"en_NG",
			"en_NZ",
			"en_SG",
			"en_TT",
			"en_ZA",
			"en_ZW",
		},
	},
	en_ca = { lang = "en_CA", aliases = { "en_CA" } },
	en_au = { lang = "en_AU", aliases = { "en_AU" } },
}

local sources = {}
for _, lang in ipairs({ "en_US", "en_AU", "en_CA", "en_GB" }) do
	table.insert(sources, {
		-- SourceForge often sends CI another file.
		url = {
			"https://downloads.sourceforge.net/project/wordlist/speller/"
				.. version
				.. "/hunspell-"
				.. lang
				.. "-large-"
				.. version
				.. ".zip",
			"https://github.com/en-wl/wordlist/releases/download/rel-"
				.. version
				.. "/hunspell-"
				.. lang
				.. "-large-"
				.. version
				.. ".zip",
		},
		sha512 = sha512[lang],
		-- Each archive in its own directory (their READMEs share names).
		extract = lang,
	})
end

metadata({
	name = "hunspell-en",
	repo = "main",
	version = version,
	revision = "1",
	description = "English Hunspell dictionaries (US, British, Canadian, Australian)",
	website = "http://wordlist.aspell.net/dicts/",
	git = "https://github.com/en-wl/wordlist",
	license = "LGPL-2.1-or-later AND LGPL-2.1-only AND BSD-3-Clause-Modification",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Kevin Atkinson and the SCOWL contributors",
		website = "http://wordlist.aspell.net/",
	},
	sub_packages = { "main", "en_gb", "en_ca", "en_au" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		en_gb = {},
		en_ca = {},
		en_au = {},
	},
	sub_provides = {
		main = { "hunspell-dictionary", "hunspell-en_US" },
		en_gb = { "hunspell-dictionary", "hunspell-en_GB" },
		en_ca = { "hunspell-dictionary", "hunspell-en_CA" },
		en_au = { "hunspell-dictionary", "hunspell-en_AU" },
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			files = { "/usr/share/hunspell/en_US.dic" },
			hints = { dnf = "hunspell-en-US", pacman = "hunspell-en_us", apt = "hunspell-en-us" },
		},
		en_gb = {
			files = { "/usr/share/hunspell/en_GB.dic" },
			hints = { dnf = "hunspell-en-GB", pacman = "hunspell-en_gb", apt = "hunspell-en-gb" },
		},
		en_ca = {
			files = { "/usr/share/hunspell/en_CA.dic" },
			hints = { dnf = "hunspell-en", pacman = "hunspell-en_ca", apt = "hunspell-en-ca" },
		},
		en_au = {
			files = { "/usr/share/hunspell/en_AU.dic" },
			hints = { dnf = "hunspell-en", pacman = "hunspell-en_au", apt = "hunspell-en-au" },
		},
	},
	tags = { "dictionary", "spellcheck", "hunspell", "english" },
	sources = sources,
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- qwebengine_convert_dict, as Arch Linux's makedepends.
					"zoi:@main/kde/qt6-webengine",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@main/hunspell",
		},
	},
	runtime = {
		sub_packages = {
			main = {
				optional = {
					"zoi:@main/hunspell: the spell checking library and tools",
				},
			},
			en_gb = {
				optional = {
					"zoi:@main/hunspell: the spell checking library and tools",
				},
			},
			en_ca = {
				optional = {
					"zoi:@main/hunspell: the spell checking library and tools",
				},
			},
			en_au = {
				optional = {
					"zoi:@main/hunspell: the spell checking library and tools",
				},
			},
		},
	},
})

function package(args)
	local sub = (args and args.sub) or "main"
	local d = dicts[sub]

	-- Arch Linux's package_hunspell-en_*() steps.
	sh.run(
		[[
		cd "$LANG_ID"
		h="$ROOT/usr/share/hunspell"
		install -vDm644 "$LANG_ID"*.dic "$LANG_ID"*.aff -t "$h"
		for alias in $ALIASES; do
			ln -s "$LANG_ID-large.aff" "$h/$alias.aff"
			ln -s "$LANG_ID-large.dic" "$h/$alias.dic"
		done
		conv="$(find /usr/lib/qt6 -name qwebengine_convert_dict -type f | head -n1)"
		test -n "$conv"
		q6="$ROOT/usr/share/qt6/qtwebengine_dictionaries"
		q5="$ROOT/usr/share/qt/qtwebengine_dictionaries"
		install -d "$q6" "$q5"
		for f in "$h"/*.dic; do
			b="$(basename "$f" .dic)"
			"$conv" "$f" "$q6/$b.bdic"
			ln -s "../../qt6/qtwebengine_dictionaries/$b.bdic" "$q5/$b.bdic"
		done
		m="$ROOT/usr/share/myspell/dicts"
		install -d "$m"
		for f in "$h"/*; do
			ln -s "/usr/share/hunspell/$(basename "$f")" "$m/"
		done
	]],
		{ LANG_ID = d.lang, ALIASES = table.concat(d.aliases, " ") }
	)
	zlicense(d.lang .. "/README_" .. d.lang .. "-large.txt", "Copyright_" .. d.lang .. "-large")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local d = dicts[sub]
	-- Hunspell with the staged dictionary: a word it knows passes, a
	-- misspelling is reported; every alias and .bdic file is there.
	sh.run(
		[[
		h="$ROOT/usr/share/hunspell"
		echo speling | hunspell -d "$h/$LANG_ID" -l | grep -qx speling
		test -z "$(echo dictionary | hunspell -d "$h/$LANG_ID" -l)"
		for alias in $ALIASES; do
			test -e "$h/$alias.dic"
			test -s "$ROOT/usr/share/qt6/qtwebengine_dictionaries/$alias.bdic"
			test -L "$ROOT/usr/share/myspell/dicts/$alias.aff"
		done
	]],
		{ LANG_ID = d.lang, ALIASES = table.concat(d.aliases, " ") }
	)
	return true
end

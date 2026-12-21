local version = ZOI.VERSION or "20260901"
local sh = REQUIRE("sh")
-- The LibreOffice English dictionaries extension, as Arch Linux takes it;
-- matches Arch Linux's sha256sums. The download URL carries an ID the
-- extensions site assigns to each upload, so it is updated with the
-- version. No signature is published.
local sha256 = "da9aa9a2cb7907be3bc4c97edefb387f1604eac231ab3cc7577173b0cdc3dd8f"
local upload = "1788231883"

-- The English thesaurus for MyThes (LibreOffice's Tools > Thesaurus), as
-- Arch Linux's mythes-en: th_en_US_v2 from the LibreOffice English
-- dictionaries extension, its index generated with th_gen_idx.pl,
-- linked for the other English locales and into /usr/share/myspell/dicts.

-- The English locales that use the US thesaurus (Arch Linux's list).
local aliases = {
	"en_AG",
	"en_AU",
	"en_BS",
	"en_BW",
	"en_BZ",
	"en_CA",
	"en_DK",
	"en_GB",
	"en_GH",
	"en_IE",
	"en_IN",
	"en_JM",
	"en_NA",
	"en_NG",
	"en_NZ",
	"en_PH",
	"en_SG",
	"en_TT",
	"en_ZA",
	"en_ZW",
}

metadata({
	name = "mythes-en",
	repo = "main",
	version = version,
	revision = "1",
	description = "English thesaurus for MyThes",
	website = "https://extensions.libreoffice.org/en/extensions/show/english-dictionaries",
	git = "https://github.com/marcoagpinto/aoo-mozilla-en-dict",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Marco A.G. Pinto and the WordNet contributors",
		website = "https://extensions.libreoffice.org/en/extensions/show/english-dictionaries",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		files = { "/usr/share/mythes/th_en_US_v2.dat" },
		hints = { dnf = "mythes-en", pacman = "mythes-en", apt = "mythes-en-us" },
	},
	tags = { "thesaurus", "dictionary", "english" },
	sources = {
		{
			url = "https://extensions.libreoffice.org/assets/downloads/41/" .. upload .. "/dict-en-" .. version .. ".oxt",
			sha256 = sha256,
			-- An .oxt is a ZIP archive; unpacked in prepare().
			extract = false,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- th_gen_idx.pl
					"zoi:@main/mythes",
					"zoi:@core/unzip",
				},
			},
		},
	},
	runtime = {
		optional = {
			"zoi:@main/mythes: the thesaurus library that reads it",
		},
	},
})

function prepare()
	sh.run([[
		rm -rf dict-en
		mkdir dict-en
		unzip -q "dict-en-$VER.oxt" -d dict-en
	]], { VER = version })
end

function package()
	-- Arch Linux's package() steps.
	sh.run(
		[[
		cd dict-en
		t="$ROOT/usr/share/mythes"
		install -dm755 "$t"
		cp -p th_en_US_v2.* "$t/"
		cd "$t"
		for dat in *.dat; do
			th_gen_idx.pl < "$dat" > "${dat%.dat}.idx"
		done
		for lang in $ALIASES; do
			ln -s th_en_US_v2.idx "th_${lang}_v2.idx"
			ln -s th_en_US_v2.dat "th_${lang}_v2.dat"
		done
		cd - >/dev/null
		m="$ROOT/usr/share/myspell/dicts"
		install -dm755 "$m"
		for f in "$t"/*; do
			ln -s "/usr/share/mythes/$(basename "$f")" "$m/"
		done
		install -Dm644 README_thesaurus.txt changelog.txt -t "$ROOT/usr/share/doc/mythes-en/"
	]],
		{ ALIASES = table.concat(aliases, " ") }
	)
	zlicense("dict-en/README_thesaurus.txt")
end

function test()
	-- The index lists the data file's entries; every alias resolves.
	sh.run(
		[[
		t="$ROOT/usr/share/mythes"
		test -s "$t/th_en_US_v2.idx"
		grep -q '^happy|' "$t/th_en_US_v2.idx"
		for lang in $ALIASES; do
			test -e "$t/th_${lang}_v2.dat"
			test -L "$ROOT/usr/share/myspell/dicts/th_${lang}_v2.idx"
		done
	]],
		{ ALIASES = table.concat(aliases, " ") }
	)
	return true
end

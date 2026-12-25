local version = ZOI.VERSION or "18.0.0"
local sh = REQUIRE("sh")
-- The Unicode Consortium's data files for this version; the hashes match
-- Alpine Linux's APKBUILD (sha512), which takes the same files Arch Linux
-- does. Unicode does not sign them. files/LICENSE is the Unicode License
-- (https://www.unicode.org/license.txt), whose BLAKE2 sum matches Arch
-- Linux's PKGBUILD.
local ucd_sha512 =
	"f1bf22ea9dda762e5b8effdc9d98aaf0b651e6038d0f76d6d37313e7f92092dc06bc36213592ee0ac2f4b06d3550d4918684050a2d8b8480e6964b6cc3f30198"
local unihan_sha512 =
	"9d35179d4906a119928bab9c8a28ae487cb3c90f19b3e8c7d704d24c081a3f67697c400e3e48989dd66184542e5a2334ff5c8a9ea72455360935dfd1965c0b53"

-- The Unicode Character Database (UnicodeData.txt, Blocks.txt, the
-- Unihan database and the rest) in /usr/share/unicode, as Arch Linux
-- installs it: the two archives themselves and their contents, with Arch
-- Linux's compatibility links (ucd, /usr/share/unicode-character-database,
-- unicode-data and unidata). IBus (@main/ibus) builds its Unicode and
-- emoji dictionaries from it.

metadata({
	name = "unicode-character-database",
	repo = "main",
	version = version,
	revision = "1",
	description = "Unicode Character Database",
	website = "https://www.unicode.org/versions/Unicode" .. version .. "/",
	license = "Unicode-3.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Unicode Consortium",
		website = "https://www.unicode.org/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "unicode-ucd", pacman = "unicode-character-database", apt = "unicode-data" },
	},
	tags = { "data", "unicode", "i18n" },
	sources = {
		{
			url = "https://www.unicode.org/Public/" .. version .. "/ucd/UCD.zip",
			name = "UCD-" .. version .. ".zip",
			sha512 = ucd_sha512,
			extract = false,
		},
		{
			url = "https://www.unicode.org/Public/" .. version .. "/ucd/Unihan.zip",
			name = "Unihan-" .. version .. ".zip",
			sha512 = unihan_sha512,
			extract = false,
		},
		{ path = "files/LICENSE" },
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/coreutils",
					"zoi:@core/unzip",
				},
			},
		},
	},
})

function package()
	-- As Arch Linux: each archive, unpacked beside itself.
	sh.run(
		[[
		d="$ROOT/usr/share/unicode"
		for x in UCD Unihan; do
			install -Dm644 "$x-$VER.zip" "$d/$x.zip"
			unzip -q -o "$x-$VER.zip" -d "$d"
		done
		chmod -R u=rwX,go=rX "$d"
		ln -s . "$d/ucd"
		for x in unicode-character-database unicode-data unidata; do
			ln -s unicode "$ROOT/usr/share/$x"
		done
	]],
		{ VER = version }
	)
	zlicense("LICENSE")
end

function test()
	sh.run(
		[[
		d="$ROOT/usr/share/unicode"
		grep -q '^0041;LATIN CAPITAL LETTER A;' "$d/UnicodeData.txt"
		grep -q "^# Blocks-$VER.txt" "$d/Blocks.txt"
		test -s "$d/Unihan_Readings.txt"
		test -s "$d/ucd/UnicodeData.txt"
		test -s "$ROOT/usr/share/unicode-character-database/UnicodeData.txt"
		test -s "$d/UCD.zip"
	]],
		{ VER = version }
	)
	return true
end

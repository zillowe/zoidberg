local version = ZOI.VERSION or "18.0.0"
local sh = REQUIRE("sh")
-- The Unicode Consortium's emoji data files for this version; the hashes
-- match Arch Linux's PKGBUILD and Alpine Linux's APKBUILD (sha512). Unicode
-- does not sign them. files/LICENSE is Arch Linux's license-from-upstream
-- (the Unicode License).
local hashes = {
	sequences = "d9a37198a58093dac60a7de7329706faa49f063349e9849b2d86d3902beee4ae7c8d65f7fcb66f6fd2a265a79e63b5a6953a53387285bf019bbff853955020f2",
	test = "c4d1a38ddcfe9ed6036865a0494ca9a49fa06ffdf66029b8af6300862137c47c0d96ab8dcfe73b55c670af5de55726a9269682b529ca9b9804b3bb1ed8e30b40",
	["zwj-sequences"] = "31981420a37d05c859310b2e0666fc60e50fee2161f434d32dfaad0b91ca05b4a607a2a0ef567eed82afa43d2ecd055d287c09a21f05fa5a1ceb31ca56e2b423",
}

-- The Unicode emoji data files (emoji-sequences.txt, emoji-test.txt and
-- emoji-zwj-sequences.txt) in /usr/share/unicode/emoji, as Arch Linux
-- installs them. IBus's emoji dictionary (@main/ibus) is built from them.

local sources = {}
for _, f in ipairs({ "sequences", "test", "zwj-sequences" }) do
	table.insert(sources, {
		url = "https://www.unicode.org/Public/" .. version .. "/emoji/emoji-" .. f .. ".txt",
		name = "emoji-" .. f .. "-" .. version .. ".txt",
		sha512 = hashes[f],
	})
end
table.insert(sources, { path = "files/LICENSE" })

metadata({
	name = "unicode-emoji",
	repo = "main",
	version = version,
	revision = "1",
	description = "Unicode Emoji Data Files",
	website = "https://www.unicode.org/emoji/",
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
		hints = { pacman = "unicode-emoji" },
	},
	tags = { "data", "unicode", "emoji" },
	sources = sources,
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/coreutils",
				},
			},
		},
	},
	runtime = {
		required = {
			-- As Arch Linux: the emoji files live in its directory.
			"zoi:@main/unicode-character-database",
		},
	},
})

function package()
	sh.run(
		[[
		for f in sequences test zwj-sequences; do
			install -Dm644 "emoji-$f-$VER.txt" "$ROOT/usr/share/unicode/emoji/emoji-$f.txt"
		done
	]],
		{ VER = version }
	)
	zlicense("LICENSE")
end

function test()
	sh.run(
		[[
		d="$ROOT/usr/share/unicode/emoji"
		for f in sequences test zwj-sequences; do
			grep -q "^# Version: ${VER%.0}" "$d/emoji-$f.txt" || grep -q "$VER" "$d/emoji-$f.txt"
		done
		grep -q 'fully-qualified' "$d/emoji-test.txt"
	]],
		{ VER = version }
	)
	return true
end

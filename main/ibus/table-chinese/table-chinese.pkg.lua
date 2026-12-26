local version = ZOI.VERSION or "1.8.15"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (GitHub release asset); the hash matches
-- Fedora's sources file (sha512; the file Fedora keeps has the release
-- asset's size). Upstream signs nothing (Arch Linux builds the git tag).
local sha512 =
	"b736a6b6462f7f2e12de60fb899ca15caa2ddd0fecac163a38c5fad4eda1a968dab75481d317e8f3cbcdddb1025fd2b7b616fa9f55c6274f0ece334f30d0f95d"

-- The Chinese input tables for IBus's table engine (@main/ibus/table),
-- compiled with its ibus-table-createdb at build time, split per input
-- method as Fedora splits them (Arch Linux ships them all in one
-- package), each with its icons and AppStream file (installed as Fedora
-- does, so they show in the software centre):
--   main:         the documentation and license
--   array:        Array 30 and Array 30 big
--   cangjie:      Cangjie 3, Cangjie 5 and Cangjie big (Fedora
--                 Workstation installs this one by default)
--   cantonese:    Cantonese, Hong Kong Cantonese and Jyutping
--   cantonyale:   Cantonese in Yale romanization
--   easy:         Easy (big)
--   erbi:         Super Erbi and Erbi Qin-Song
--   quick:        Quick 3, Quick 5 and Quick Classic
--   scj:          Smart Cangjie 6
--   stroke5:      Stroke 5
--   wu:           Wu (Shanghainese) pronunciation
--   wubi-haifeng: Haifeng Wubi 86
--   wubi-jidian:  Jidian Wubi 86
--   yong:         YongMa
-- Installing the package installs every table (as Arch Linux). The tables'
-- licenses differ (Fedora's per-table license tags; LicenseRef-Fedora-
-- UltraPermissive marks the free tables whose notice only asks to keep
-- it). Upstream has no tests; test() opens each staged table database.

local tables = {
	array = { "array30", "array30-big" },
	cangjie = { "cangjie3", "cangjie5", "cangjie-big" },
	cantonese = { "cantonese", "cantonhk", "jyutping" },
	cantonyale = { "cantonyale" },
	easy = { "easy-big" },
	erbi = { "erbi", "erbi-qs" },
	quick = { "quick3", "quick5", "quick-classic" },
	scj = { "scj6" },
	stroke5 = { "stroke5" },
	wu = { "wu" },
	["wubi-haifeng"] = { "wubi-haifeng86" },
	["wubi-jidian"] = { "wubi-jidian86" },
	yong = { "yong" },
}
-- The AppStream file of each sub-package, by upstream's name.
local metainfo = {
	array = "array",
	cangjie = "cangjie",
	cantonese = "cantonese",
	cantonyale = "cantonyale",
	easy = "easy",
	erbi = "erbi",
	quick = "quick",
	scj = "scj",
	stroke5 = "stroke5",
	wu = "wu",
	["wubi-haifeng"] = "wubi-haifeng86",
	["wubi-jidian"] = "wubi-jidian86",
	yong = "yong",
}
-- Every sub-package needs the engine and the base package.
local table_runtime = {
	required = {
		"zoi:@main/ibus/table",
		"zoi:@main/ibus/table-chinese",
	},
}

metadata({
	name = "table-chinese",
	repo = "main/ibus",
	version = version,
	revision = "1",
	description = "Chinese input tables for IBus",
	website = "https://github.com/mike-fabian/ibus-table-chinese",
	git = "https://github.com/mike-fabian/ibus-table-chinese",
	license = "GPL-3.0-or-later AND GPL-3.0-only AND GPL-2.0-or-later AND GPL-2.0-only AND MIT AND 0BSD AND LicenseRef-Fedora-UltraPermissive",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Ding-Yi Chen, Mike Fabian and the table authors",
		website = "https://github.com/mike-fabian/ibus-table-chinese",
	},
	sub_packages = {
		"main",
		"array",
		"cangjie",
		"cantonese",
		"cantonyale",
		"easy",
		"erbi",
		"quick",
		"scj",
		"stroke5",
		"wu",
		"wubi-haifeng",
		"wubi-jidian",
		"yong",
	},
	main_subs = {
		"main",
		"array",
		"cangjie",
		"cantonese",
		"cantonyale",
		"easy",
		"erbi",
		"quick",
		"scj",
		"stroke5",
		"wu",
		"wubi-haifeng",
		"wubi-jidian",
		"yong",
	},
	replaces = { "@main/ibus-table-chinese<=1.8.15" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = { hints = { dnf = "ibus-table-chinese", pacman = "ibus-table-chinese" } },
		array = { hints = { dnf = "ibus-table-chinese-array", pacman = "ibus-table-chinese" } },
		cangjie = {
			hints = { dnf = "ibus-table-chinese-cangjie", pacman = "ibus-table-chinese", apt = "ibus-table-cangjie" },
		},
		cantonese = { hints = { dnf = "ibus-table-chinese-cantonese", pacman = "ibus-table-chinese" } },
		cantonyale = { hints = { dnf = "ibus-table-chinese-cantonyale", pacman = "ibus-table-chinese" } },
		easy = { hints = { dnf = "ibus-table-chinese-easy", pacman = "ibus-table-chinese" } },
		erbi = { hints = { dnf = "ibus-table-chinese-erbi", pacman = "ibus-table-chinese" } },
		quick = { hints = { dnf = "ibus-table-chinese-quick", pacman = "ibus-table-chinese" } },
		scj = { hints = { dnf = "ibus-table-chinese-scj", pacman = "ibus-table-chinese" } },
		stroke5 = { hints = { dnf = "ibus-table-chinese-stroke5", pacman = "ibus-table-chinese" } },
		wu = { hints = { dnf = "ibus-table-chinese-wu", pacman = "ibus-table-chinese" } },
		["wubi-haifeng"] = { hints = { dnf = "ibus-table-chinese-wubi-haifeng", pacman = "ibus-table-chinese" } },
		["wubi-jidian"] = { hints = { dnf = "ibus-table-chinese-wubi-jidian", pacman = "ibus-table-chinese" } },
		yong = { hints = { dnf = "ibus-table-chinese-yong", pacman = "ibus-table-chinese" } },
	},
	tags = { "input-method", "i18n", "chinese", "data" },
	sources = {
		{
			url = "https://github.com/mike-fabian/ibus-table-chinese/releases/download/"
				.. version
				.. "/ibus-table-chinese-"
				.. version
				.. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cmake",
					"zoi:@core/gawk",
					"zoi:@core/glibc",
					"zoi:@core/ninja",
					"zoi:@core/python",
					"zoi:@core/sed",
					"zoi:@main/ibus/table",
					"zoi:@main/ibus/table:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@main/ibus/table",
				},
			},
			array = table_runtime,
			cangjie = table_runtime,
			cantonese = table_runtime,
			cantonyale = table_runtime,
			easy = table_runtime,
			erbi = table_runtime,
			quick = table_runtime,
			scj = table_runtime,
			stroke5 = table_runtime,
			wu = table_runtime,
			["wubi-haifeng"] = table_runtime,
			["wubi-jidian"] = table_runtime,
			yong = table_runtime,
		},
	},
})

local src = "ibus-table-chinese-" .. version

-- The staged files of the table sub-package `sub`.
local function sub_files(sub)
	local out = { "usr/share/metainfo/ibus-table-chinese-" .. metainfo[sub] .. ".appdata.xml" }
	for _, name in ipairs(tables[sub]) do
		table.insert(out, "usr/share/ibus-table/tables/" .. name .. ".db")
		table.insert(out, "usr/share/ibus-table/icons/" .. name .. ".*")
	end
	return out
end

function build()
	once.run("built", function()
		cmake.configure(src, "build", {})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	-- Registered as AppStream components, as Fedora does.
	sh.run(
		[[install -Dm644 -t "$ROOT/usr/share/metainfo" "$SRC"/metainfo/*.appdata.xml]],
		{ SRC = src }
	)
	if sub == "main" then
		sh.run([[rm -r "$ROOT/usr/share/ibus-table" "$ROOT/usr/share/metainfo"]])
		zlicense(src .. "/COPYING")
	else
		files.keep(sub_files(sub))
		zlicense(src .. "/COPYING")
		if sub == "wubi-haifeng" then
			zlicense(src .. "/tables/wubi-haifeng/COPYING", "COPYING.wubi-haifeng")
		end
	end
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "main" then
		sh.run([[test -s "$ROOT/usr/share/doc/ibus-table-chinese/README"]])
		return true
	end
	-- Each staged table is an ibus-table database with phrases in it.
	sh.run(
		[=[
		for name in $TABLES; do
			db="$ROOT/usr/share/ibus-table/tables/$name.db"
			python3 - "$db" <<'PY'
import sqlite3, sys
con = sqlite3.connect('file:' + sys.argv[1] + '?mode=ro', uri=True)
n = con.execute('SELECT COUNT(*) FROM phrases').fetchone()[0]
assert n > 0, (sys.argv[1], n)
PY
			ls "$ROOT"/usr/share/ibus-table/icons/"$name".* >/dev/null
		done
		ls "$ROOT"/usr/share/metainfo/ibus-table-chinese-*.appdata.xml >/dev/null
	]=],
		{ TABLES = table.concat(tables[sub], " ") }
	)
	return true
end

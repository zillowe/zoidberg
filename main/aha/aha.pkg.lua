local version = ZOI.VERSION or "0.5.1"
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag; the hash matches Alpine Linux's
-- APKBUILD (sha512). Arch Linux builds the same tag from git and upstream
-- signs nothing, so the hash pins it.
local sha512 =
	"0eb88e681208c0956e344d6574f9d7ba155d38bfb386d0a9f17022c5e925fb16d0efb6aa04804191b4cac1697a87a0f16ba51bcd97b6135cc7606046eaf89288"

-- As Arch Linux: aha, which turns ANSI colour escape sequences into HTML
-- (KInfoCenter shows the output of command-line tools with it), and its
-- man page. Upstream has no test suite, so test() converts a coloured
-- line with the staged program.

metadata({
	name = "aha",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Ansi HTML Adapter: convert ANSI escape sequences to HTML",
	website = "https://github.com/theZiz/aha",
	git = "https://github.com/theZiz/aha",
	license = "LGPL-2.0-or-later OR MPL-1.1",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Alexander Matthes",
		website = "https://github.com/theZiz",
	},
	bins = { "aha" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "aha" },
		hints = { dnf = "aha", pacman = "aha" },
	},
	tags = { "cli", "html", "ansi", "terminal" },
	sources = {
		{
			url = "https://github.com/theZiz/aha/archive/" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/make",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
		},
	},
})

local src = "aha-" .. version

function build()
	sh.run([[make -C "$SRC"]], { SRC = src })
end

function package()
	sh.run([[make -C "$SRC" PREFIX=/usr DESTDIR="$ROOT" install]], { SRC = src })
	zlicense(src .. "/LICENSE.LGPLv2+")
	zlicense(src .. "/LICENSE.MPL1.1")
end

function test()
	sh.run([[
		test -x "$ROOT/usr/bin/aha"
		test -f "$ROOT/usr/share/man/man1/aha.1"
		printf '\033[31mred\033[0m\n' | "$ROOT/usr/bin/aha" --no-header | grep -q 'color:red;'
	]])
	return true
end

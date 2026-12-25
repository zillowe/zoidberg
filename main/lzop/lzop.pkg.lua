local version = ZOI.VERSION or "1.04"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Arch Linux's sha512sums,
-- Fedora's sources file and Alpine Linux's sha512sums (SHA512). Upstream
-- signs nothing.
local sha512 =
	"5829b4495ffefab549aa697a05c536ce593c572c9eee6004460583a0090abcd317c6074c4f981dfee6be61ac8d127f02dd37053b6cb782af64db41586a8bbb6e"

-- lzop, a fast file compressor in the style of gzip built on LZO
-- (@core/lzo), as Arch Linux builds it. Ark (@main/kde/ark) and Krusader
-- (@main/kde/krusader) run lzop for .lzo archives. Upstream's make check
-- compresses its own sources with the freshly built lzop and compares the
-- results; test() then round-trips a file with the staged one.

metadata({
	name = "lzop",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "File compressor using lzo lib",
	website = "https://www.lzop.org/",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Markus F.X.J. Oberhumer",
		website = "https://www.oberhumer.com/",
	},
	bins = { "lzop" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "lzop" },
		hints = { dnf = "lzop", pacman = "lzop", apt = "lzop" },
	},
	tags = { "compression", "lzo", "cli" },
	sources = {
		{
			url = "https://www.lzop.org/download/lzop-" .. version .. ".tar.gz",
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
					"zoi:@core/lzo",
					"zoi:@core/make",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/lzo",
		},
	},
})

local src = "lzop-" .. version

function build()
	once.run("built", function()
		autotools.configure(src, { "--mandir=/usr/share/man" })
		autotools.make(src, {})
	end)
end

function package()
	autotools.install(src)
	zlicense(src .. "/COPYING")
end

function test()
	autotools.check(src, {})
	-- A file compressed with the staged lzop tests good and decompresses
	-- unchanged.
	sh.run([[
		w="$(mktemp -d "$PWD/lzop-test.XXXXXX")"
		seq 1 20000 > "$w/t"
		"$ROOT/usr/bin/lzop" -o "$w/t.lzo" "$w/t"
		"$ROOT/usr/bin/lzop" -t "$w/t.lzo"
		"$ROOT/usr/bin/lzop" -dc "$w/t.lzo" | cmp - "$w/t"
		rm -rf "$w"
		ls "$ROOT"/usr/share/man/man1/lzop.1* >/dev/null
	]])
	return true
end

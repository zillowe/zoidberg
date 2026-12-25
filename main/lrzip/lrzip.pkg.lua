local version = ZOI.VERSION or "0.7.4"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (the .tar.xz asset of the GitHub release);
-- the hash is the sha256 digest GitHub publishes for that asset (Arch Linux
-- builds from the git tag; no distribution pins this tarball yet). Upstream
-- signs nothing.
local sha256 = "296b0987bfbb5060bc4dd5ca13f90ebe9ff38bb7a36fb42cccbe889dbc57b762"

-- lrzip, Con Kolivas' long-range compressor (rzip preprocessing, then LZMA,
-- LZO, bzip2, gzip or ZPAQ), as Arch Linux builds it: lzo, lz4, bzip2 and
-- zlib from the system, the manual pages generated with pod2man. On x86
-- ZPAQ models are compiled to machine code at run time (upstream's
-- configure turns the JIT off on other architectures). Upstream's own
-- checks (unit tests and round-trip, regression and checksum scripts) run
-- in test(), as Arch Linux's check() runs them. Ark (@main/kde/ark) and
-- Krusader (@main/kde/krusader) run lrzip for .lrz archives. Upstream's
-- 0.7 series follows 0.660 (Arch Linux adds an epoch for it; this package
-- starts at 0.7.4 and needs none).

metadata({
	name = "lrzip",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Multi-threaded compression with rzip/lzma, lzo, and zpaq",
	website = "https://github.com/ckolivas/lrzip",
	git = "https://github.com/ckolivas/lrzip",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Con Kolivas",
		website = "https://github.com/ckolivas",
	},
	bins = { "lrzip", "lrunzip", "lrzcat", "lrztar", "lrzuntar", "lrz" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "lrzip" },
		hints = { dnf = "lrzip", pacman = "lrzip", apt = "lrzip" },
	},
	tags = { "archive", "compression", "lzma", "cli" },
	sources = {
		{
			url = "https://github.com/ckolivas/lrzip/releases/download/v"
				.. version
				.. "/lrzip-"
				.. version
				.. ".tar.xz",
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/bzip2",
					"zoi:@core/gcc",
					"zoi:@core/libtool",
					"zoi:@core/lz4",
					"zoi:@core/lzo",
					"zoi:@core/make",
					-- pod2man, for the manual pages
					"zoi:@core/perl",
					"zoi:@core/pkgconf",
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/bzip2",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/lz4",
			"zoi:@core/lzo",
			"zoi:@core/zlib",
		},
	},
})

local src = "lrzip-" .. version

function prepare()
	once.run("prepared", function()
		-- The release tarball ships configure; generate it only if a
		-- release ever comes without it.
		sh.run([[cd "$SRC" && { test -x configure || autoreconf -fi; }]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		-- perl's pod2man is in core_perl, which only login shells have on PATH.
		sh.run(
			[[
			export PATH="$PATH:/usr/bin/core_perl"
			cd "$SRC"
			./configure --prefix=/usr
			make -j"$(nproc)"
		]],
			{ SRC = src }
		)
	end)
end

function package()
	autotools.install(src)
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's checks; then a file compressed with the staged lrzip
	-- decompresses unchanged.
	autotools.check(src, {})
	sh.run([[
		w="$(mktemp -d "$PWD/lrzip-test.XXXXXX")"
		seq 1 20000 > "$w/t"
		cp "$w/t" "$w/orig"
		"$ROOT/usr/bin/lrzip" -q -D "$w/t"
		test -f "$w/t.lrz" && test ! -e "$w/t"
		"$ROOT/usr/bin/lrunzip" -q -D "$w/t.lrz"
		cmp "$w/t" "$w/orig"
		rm -rf "$w"
		test -L "$ROOT/usr/bin/lrzcat"
		ls "$ROOT"/usr/share/man/man1/lrzip.1* >/dev/null
	]])
	return true
end

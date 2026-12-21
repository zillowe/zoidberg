local version = ZOI.VERSION or "0.8.4"
local sha512 = "1585ae3f3feded2492e43f4dd5dd43183329c57ffe92afa907f71eb26deaf34beab4434458a2d87e8795a4226339c5b0b493bd8a9186bb6f0c752fa1fdef10e3"
-- Upstream publishes no release tarball and does not sign releases, so this
-- is GitHub's archive of the v<version> tag. The hash matches the one Gentoo
-- records for the same archive (dev-libs/xxhash Manifest).

metadata({
	name = "xxhash",
	repo = "core",
	version = version,
	revision = "4",
	debug = { sub_package = true },
	description = "Extremely fast non-cryptographic hash algorithm",
	website = "https://cyan4973.github.io/xxHash/",
	license = "BSD-2-Clause AND GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Yann Collet",
		website = "https://github.com/Cyan4973/xxHash",
	},
	bins = { "xxhsum", "xxh32sum", "xxh64sum", "xxh128sum", "xxh3sum" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libxxhash.so.0" },
		hints = { dnf = "xxhash-libs", pacman = "xxhash" },
	},
	tags = { "c", "library", "cli", "hash" },
	sources = {
		{
			url = "https://github.com/Cyan4973/xxHash/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "xxhash-" .. version .. ".tar.gz",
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

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function build()
	cmd(
		[[
		make -j"$(nproc)" PREFIX=/usr DISPATCH=1 -C "xxHash-$VER"
	]],
		opts
	)
end

function package()
	cmd(
		[[
		mkdir -p "$ROOT"
		make PREFIX=/usr DISPATCH=1 DESTDIR="$ROOT" -C "xxHash-$VER" install
	]],
		opts
	)

	-- The library is BSD-2-Clause; the xxhsum command line tool is GPL-2.0-or-later.
	zlicense("xxHash-" .. version .. "/LICENSE")
	zlicense("xxHash-" .. version .. "/cli/COPYING", "COPYING.cli")
end

function test()
	-- The staged xxhsum hashes a known input to xxHash's reference values
	-- (XXH64 and XXH32 of "abc"), and checks a sum file it wrote.
	cmd(
		[[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		X="$ROOT/usr/bin/xxhsum"
		"$X" --version 2>&1 | grep -qF "$VER"
		printf abc > xxh-test.txt
		"$X" -H1 xxh-test.txt | grep -q '^44bc2cf5ad770999 '
		"$X" -H0 xxh-test.txt | grep -q '^32d153ff '
		"$X" -H1 xxh-test.txt > xxh-test.sum
		"$X" -c xxh-test.sum
		rm -f xxh-test.txt xxh-test.sum
	]],
		opts
	)
	return true
end

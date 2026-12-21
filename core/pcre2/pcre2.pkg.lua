local version = ZOI.VERSION or "10.50"
local sha512 = "7b0d892fa3a8a56a2b2dfb0cb33772d49d8f51ba0f08d522ed2b8e6f01569f3086755088719f533aa48360e42bb583c16a6eee2abc9c7c165a0e25f11905bce5"
-- Release signing key (Nicholas Wilson), one of the PCRE2 release keys listed by
-- Arch Linux.
local signing_key = "A95536204A3BB489715231282A98E77EB6F24CA8"

metadata({
	name = "pcre2",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A library that implements Perl 5-style regular expressions. 2nd version",
	website = "https://github.com/PCRE2Project/pcre2",
	license = "BSD-2-Clause AND BSD-3-Clause WITH PCRE2-exception",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The PCRE2 Project",
		website = "https://github.com/PCRE2Project/pcre2",
	},
	bins = { "pcre2-config", "pcre2grep", "pcre2test" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libpcre2-16.so.0", "libpcre2-32.so.0", "libpcre2-8.so.0", "libpcre2-posix.so.3" },
		hints = { dnf = "pcre2-utf16 pcre2-utf32 pcre2", pacman = "pcre2" },
	},
	tags = { "c", "library", "regex" },
	sources = {
		{
			url = "https://github.com/PCRE2Project/pcre2/releases/download/pcre2-" .. version .. "/pcre2-" .. version .. ".tar.bz2",
			sha512 = sha512,
			sig = ".sig",
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bzip2",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/readline",
					"zoi:@core/tar",
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bzip2",
			"zoi:@core/glibc",
			"zoi:@core/readline",
			"zoi:@core/zlib",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function prepare()
	cmd(
		[[
		cd "pcre2-$VER"
		# Extract licenses (the release tarball bundles sljit in deps/sljit)
		cp -v deps/sljit/LICENSE ../BSD-2-Clause.txt
		sed -n '70,94p' LICENCE.md > ../BSD-3-Clause.txt
		sed -n '100,104p' LICENCE.md > ../PCRE2-exception.txt
	]],
		opts
	)
end

function build()
	-- Fat LTO objects for the static libraries
	cmd(
		[[
		cd "pcre2-$VER"
		CFLAGS="${CFLAGS:-} -ffat-lto-objects" \
		CXXFLAGS="${CXXFLAGS:-} -ffat-lto-objects" \
		./configure \
			--enable-jit \
			--enable-pcre2-16 \
			--enable-pcre2-32 \
			--enable-pcre2grep-libbz2 \
			--enable-pcre2grep-libz \
			--enable-pcre2test-libreadline \
			--prefix=/usr
		make -j"$(nproc)"
	]],
		opts
	)
end

function package()
	cmd(
		[[
		make -C "pcre2-$VER" DESTDIR="$ROOT" install
	]],
		opts
	)

	-- Split out of LICENCE.md and deps/sljit/LICENSE in prepare(), as Arch does.
	zlicense("BSD-2-Clause.txt")
	zlicense("BSD-3-Clause.txt")
	zlicense("PCRE2-exception.txt")
end

function test()
	-- Upstream's test suite (8-, 16- and 32-bit libraries, JIT), as Arch
	-- Linux's check() runs it, serially; then the staged tools: JIT
	-- support compiled in, and pcre2grep matching.
	cmd(
		[[
		make -C "pcre2-$VER" -j1 check
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		# -C jit prints 1 with JIT support, and exits with that value too.
		test "$("$ROOT/usr/bin/pcre2test" -C jit || true)" = 1
		printf 'zoi 1.36\n' | "$ROOT/usr/bin/pcre2grep" -o '\d+\.\d+' | grep -qx '1.36'
	]],
		opts
	)
	return true
end

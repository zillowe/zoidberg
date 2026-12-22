local version = ZOI.VERSION or "3.8.11"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
local sha512 =
	"7e9145c51d389ae5fa4e64c9a791dcbe4960ae064ebefa40d73d6079180af17795d7d0f9dffc939f9d050b9be2669f45115bb89a9466f43617e731edab57ccf1"
-- Release signing key (Martin Matuska <mm@FreeBSD.org>), one of the two
-- keys in Arch Linux's validpgpkeys. The hash is Gentoo's
-- (app-arch/libarchive Manifest).
local signing_key = "659C84C0E23EA1FA97E0B58CC040B508D63D2B36"

-- As Arch Linux builds it, with its license extracts and upstream's test
-- suite. Rocky Linux ships 3.7.7 with CVE backports; their upstream fixes
-- (2025-25724, 2026-4424, -14164, -15028, -16517) are in 3.8.x.

metadata({
	name = "libarchive",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Multi-format archive and compression library",
	website = "https://libarchive.org/",
	license = "BSD-2-Clause AND BSD-4-Clause-UC AND (Apache-2.0 OR CC0-1.0 OR OpenSSL)",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The libarchive developers",
		website = "https://github.com/libarchive/libarchive",
	},
	bins = { "bsdcat", "bsdcpio", "bsdtar", "bsdunzip" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libarchive.so.13" },
		hints = { dnf = "libarchive", pacman = "libarchive" },
	},
	tags = { "c", "library", "cli", "archive", "compression" },
	sources = {
		{
			url = {
				"https://github.com/libarchive/libarchive/releases/download/v" .. version .. "/libarchive-" .. version .. ".tar.xz",
				"https://libarchive.org/downloads/libarchive-" .. version .. ".tar.xz",
			},
			sha512 = sha512,
			sig = ".asc",
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/acl:dev",
					"zoi:@core/bzip2",
					"zoi:@core/gcc",
					"zoi:@core/libxml2",
					"zoi:@core/lz4",
					"zoi:@core/make",
					"zoi:@core/openssl",
					"zoi:@core/pkgconf",
					"zoi:@core/tar",
					"zoi:@core/xz",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/acl:libs",
			"zoi:@core/bzip2",
			"zoi:@core/glibc",
			"zoi:@core/libxml2",
			"zoi:@core/lz4",
			"zoi:@core/openssl",
			"zoi:@core/xz",
			"zoi:@core/zlib",
			"zoi:@core/zstd",
		},
	},
})

local src = "libarchive-" .. version

function build()
	-- Arch's options (--without-nettle --disable-static). Every optional
	-- library is chosen explicitly so the build machine's extra libraries
	-- (libb2, lzo, mbedtls, expat ...) are never picked up: only those in
	-- the runtime dependencies above are linked.
	autotools.configure(src, {
		"--disable-static",
		"--enable-acl",
		"--enable-xattr",
		"--enable-posix-regex-lib=libc",
		"--with-zlib",
		"--with-bz2lib",
		"--with-lzma",
		"--with-lz4",
		"--with-zstd",
		"--with-openssl",
		"--with-xml2",
		"--with-iconv",
		"--without-libb2",
		"--without-lzo2",
		"--without-mbedtls",
		"--without-nettle",
		"--without-expat",
	})
	autotools.make(src)
end

function package()
	autotools.install(src)
	-- As Arch Linux: the BSD-2-Clause text from COPYING and the
	-- BSD-4-Clause-UC notice of the compress filter, which COPYING only
	-- refers to (libarchive issue 2385).
	sh.run(
		[[
		find "$ROOT/usr/lib" -name '*.la' -delete
		sed -n '43,65p' "$SRC/COPYING" > BSD-2-Clause.txt
		sed -n '33,62p' "$SRC/libarchive/archive_read_support_filter_compress.c" > BSD-4-Clause-UC.txt
	]],
		{ SRC = src }
	)
	zlicense(src .. "/COPYING")
	zlicense("BSD-2-Clause.txt")
	zlicense("BSD-4-Clause-UC.txt")
	zdoc(src .. "/NEWS")
	zdoc(src .. "/README.md")
end

function test()
	-- Upstream's test suite (libarchive, bsdtar, bsdcpio, bsdcat, bsdunzip),
	-- as Arch Linux runs it; then round trips through the staged bsdtar in
	-- each compressed format it was built with. Run as root, the suite
	-- switches to the user nobody, whose shells may not write the tests'
	-- output in the build environment: it stays root there, and leaves out
	-- the one check that expects a directory's mode to stop it.
	sh.run(
		[[
		sed -i 's/tuser = "nobody"/tuser = "root"/' "$SRC/test_utils/test_main.c"
		sed -i 's/^\tcreate_fail(ae, EACCES,/\tif (geteuid() != 0) create_fail(ae, EACCES,/' \
			"$SRC/libarchive/test/test_write_disk.c"
		grep -q 'geteuid() != 0) create_fail' "$SRC/libarchive/test/test_write_disk.c"
	]],
		{ SRC = src }
	)
	autotools.check(src)
	sh.run([[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		t="$ROOT/usr/bin/bsdtar"
		"$t" --version | grep -q 'zlib.*liblzma.*bz2lib.*liblz4.*libzstd'
		w="$(mktemp -d "$PWD/libarchive-test.XXXXXX")"
		cd "$w"
		mkdir in
		seq 1 5000 > in/numbers
		printf 'zoi\n' > in/name
		for z in -z -j -J --lz4 --zstd; do
			"$t" -c $z -f a -C in .
			rm -rf out && mkdir out
			"$t" -x -f a -C out
			diff -r in out
		done
		"$t" -c --format zip -f a.zip -C in .
		"$t" -t -f a.zip | grep -qx './numbers'
		cd - >/dev/null
		rm -rf "$w"
	]])
	return true
end

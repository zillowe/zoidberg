local version = ZOI.VERSION or "2.2.1"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash is Arch Linux's sha512sums for
-- 2.2.1 (Fedora and Alpine Linux still package 1.4 and 2.0), and the
-- release is checked against its signature.
local sha512 =
	"b5fc2f18806c645e42f0060319e9730b247facd255d3d1d4050bcc3ef1a810a35f3ff6a25c2892b98ca0afc61caf8c296355d5b0670d230b6282722996d28b32"
-- Olly Betts, Xapian's maintainer (Arch Linux's validpgpkeys), from
-- keyserver.ubuntu.com without the third-party certifications.
local signing_key = "08E2400FF7FE8FEDE3ACB52818147B073BAD2B07"

-- Xapian, the probabilistic full-text search engine library, as Arch Linux
-- builds it (the build system regenerated with autoreconf first), with its command-line tools (xapian-delve, xapian-compact, the
-- remote and replication servers, ...) and stopword lists. Akonadi Search
-- (@main/kde/akonadi-search) indexes mail, contacts and events with it.
-- Upstream's test suite runs in test() as Arch Linux runs it
-- (AUTOMATED_TESTING=1 skips the timed scalability tests).
--   main: libxapian, the tools, stopwords and manual pages
--   dev:  headers, .so link and libtool archive (xapian-config needs it,
--         as in Arch Linux), xapian-config, pkg-config file, CMake package
--         and Autoconf macros
--   docs: the API reference and guides (HTML, shipped prebuilt in the
--         tarball; Arch Linux's xapian-core-docs)

metadata({
	name = "xapian-core",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Open source search engine library",
	website = "https://xapian.org/",
	git = "https://git.xapian.org/xapian",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Xapian project",
		website = "https://xapian.org/",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {
			"copydatabase",
			"simpleexpand",
			"simpleindex",
			"simplesearch",
			"xapian-check",
			"xapian-compact",
			"xapian-delve",
			"xapian-metadata",
			"xapian-pos",
			"xapian-progsrv",
			"xapian-quest",
			"xapian-replicate",
			"xapian-replicate-server",
			"xapian-tcpsrv",
		},
		dev = { "xapian-config" },
		docs = {},
	},
	sub_provides = {
		main = { "libxapian.so" },
		dev = {},
		docs = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libxapian.so.45" },
			hints = { dnf = "xapian-core-libs", pacman = "xapian-core" },
		},
	},
	tags = { "search", "full-text", "library", "database" },
	sources = {
		{
			url = "https://oligarchy.co.uk/xapian/" .. version .. "/xapian-core-" .. version .. ".tar.xz",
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
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/gcc",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/util-linux:libs",
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/util-linux:libs",
					"zoi:@core/zlib",
				},
			},
			dev = {
				required = {
					-- xapian-config is a shell script.
					"zoi:@core/bash",
					"zoi:@main/xapian-core",
				},
			},
			docs = {},
		},
	},
})

local src = "xapian-core-" .. version
local dev_files = {
	"usr/bin/xapian-config",
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libxapian.la",
	"usr/lib/libxapian.so",
	"usr/lib/pkgconfig",
	"usr/share/aclocal",
	"usr/share/man/man1/xapian-config.1*",
}

function build()
	once.run("built", function()
		-- As Arch Linux: the build system regenerated first.
		sh.run([[cd "$SRC" && autoreconf -vfi]], { SRC = src })
		autotools.configure(src, { "--disable-static" })
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	-- The documentation goes to docs, as Arch Linux splits it.
	if sub == "main" then
		files.remove(dev_files)
		files.remove({ "usr/share/doc" })
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "docs" then
		files.keep({ "usr/share/doc" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests, then the tools index and search a few lines.
		main = [[
			make -C "$SRC" -j"$(nproc)" AUTOMATED_TESTING=1 VALGRIND= check
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			test -e "$ROOT/usr/lib/libxapian.so.45"
			test ! -e "$ROOT/usr/lib/libxapian.so"
			test -f "$ROOT/usr/share/xapian-core/stopwords/english.list"
			db="$(mktemp -d "$PWD/xapian-test.XXXXXX")"
			printf 'zoi installs packages\n\nakonadi indexes mail\n' | "$ROOT/usr/bin/simpleindex" "$db/db"
			"$ROOT/usr/bin/simplesearch" "$db/db" akonadi | grep -q 'indexes mail'
			"$ROOT/usr/bin/xapian-delve" "$db/db" | grep -q 'documents = 2'
			"$ROOT/usr/bin/xapian-check" "$db/db" >/dev/null
			rm -rf "$db"
		]],
		dev = [[
			test -f "$ROOT/usr/include/xapian.h"
			test -f "$ROOT/usr/lib/cmake/xapian/xapian-config.cmake"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion xapian-core)" = "$VER"
			test "$("$ROOT/usr/bin/xapian-config" --version | awk '{print $NF}')" = "$VER"
			test -L "$ROOT/usr/lib/libxapian.so"
		]],
		docs = [[test -s "$ROOT/usr/share/doc/xapian-core/index.html"]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end

local version = ZOI.VERSION or "1.2.80"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Arch Linux's PKGBUILD and
-- Fedora's sources file (sha512). Upstream signs nothing.
local sha512 =
	"9fe0a92c9a76db5ce06ef4d5a551c05930f2a9c065ab695b030fdaf45692bfe88d91f1b75791f50d0772c699567744cd74f3ef407172874d4bba467989d54328"

-- Kyoto Cabinet, a DBM library (hash and B+ tree databases) in C++ with a
-- C API, as Arch Linux builds it: zlib compression, no CPU-specific
-- optimization (--disable-opt), without the static library (as Fedora).
-- libpinyin (@main/libpinyin) keeps its user dictionaries in it.
-- Upstream's tests run in test(), as Fedora's %check runs them.
-- Split into main (the library and the kc* database tools with their
-- manual pages), dev (headers, .so link and pkg-config file) and docs (the
-- HTML API reference; Arch keeps everything in the one package).

metadata({
	name = "kyotocabinet",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A straightforward implementation of DBM",
	website = "https://dbmx.net/kyotocabinet/",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Mikio Hirabayashi (FAL Labs)",
		website = "https://dbmx.net/kyotocabinet/",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {
			"kccachetest",
			"kcdirmgr",
			"kcdirtest",
			"kcforestmgr",
			"kcforesttest",
			"kcgrasstest",
			"kchashmgr",
			"kchashtest",
			"kclangctest",
			"kcpolymgr",
			"kcpolytest",
			"kcprototest",
			"kcstashtest",
			"kctreemgr",
			"kctreetest",
			"kcutilmgr",
			"kcutiltest",
		},
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libkyotocabinet.so" },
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
			libs = { "libkyotocabinet.so.16" },
			hints = { dnf = "kyotocabinet-libs", pacman = "kyotocabinet", apt = "libkyotocabinet16v5" },
		},
	},
	tags = { "c++", "library", "database" },
	sources = {
		{
			url = "https://dbmx.net/kyotocabinet/pkg/kyotocabinet-" .. version .. ".tar.gz",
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
					"zoi:@core/pkgconf",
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
					"zoi:@core/zlib",
				},
			},
			dev = {
				required = {
					"zoi:@main/kyotocabinet",
				},
			},
			docs = {},
		},
	},
})

local src = "kyotocabinet-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libkyotocabinet.so",
	"usr/lib/pkgconfig",
}
local docs_files = { "usr/share/doc" }

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-opt" })
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[rm -f "$ROOT"/usr/lib/libkyotocabinet.a]])
	if sub == "main" then
		files.remove(dev_files)
		files.remove(docs_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "docs" then
		files.keep(docs_files)
	end

	zlicense(src .. "/COPYING")
	zlicense(src .. "/FOSSEXCEPTION")
	zlicense(src .. "/LINKEXCEPTION")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (as Fedora's %check), then a hash database
		-- written and read back with the staged tools.
		main = [[
			make -C "$SRC" check
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			test -e "$ROOT/usr/lib/libkyotocabinet.so.16"
			"$ROOT/usr/bin/kchashmgr" create casket.kch
			"$ROOT/usr/bin/kchashmgr" set casket.kch key value
			test "$("$ROOT/usr/bin/kchashmgr" get casket.kch key)" = value
		]],
		dev = [[
			test -f "$ROOT/usr/include/kcpolydb.h"
			test -f "$ROOT/usr/include/kclangc.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion kyotocabinet)" = "$VER"
		]],
		docs = [[test -d "$ROOT/usr/share/doc/kyotocabinet"]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end

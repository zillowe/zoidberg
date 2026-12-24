local version = ZOI.VERSION or "3.2.1"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the v3.2.1 tag (Arch Linux builds the same tag from
-- git); the hash matches Fedora's sources file (sha512). Upstream signs
-- nothing. patches/0001 is Arch Linux's; its BLAKE2 sum matches the
-- PKGBUILD.
local sha512 =
	"645dbf3ac8e6e9fcff54940b454318308690f8093fd124b694073df4f583827183ca900d809c7592cbf5927c21694fa017ab3a0004afa4892b634259780025fa"

-- The Snowball compiler and the libstemmer stemming library (AppStream's
-- and TinySPARQL's search, @main/appstream and @main/gnome/tinysparql), as
-- Arch Linux builds them, with Arch Linux's patch making libstemmer a
-- versioned shared library that exports only sb_stemmer_* (patches/0001).
-- Split as Arch Linux splits it (Arch's package names in brackets):
--   main:       snowball and stemwords [snowball]
--   libstemmer: libstemmer.so.0 [libstemmer]
--   dev:        libstemmer.h and the .so link (Arch keeps them in
--               libstemmer)
-- Upstream's tests need the separate snowball-data repository, so, as in
-- Arch Linux, they are not run; test() stems words with the staged
-- stemwords.

metadata({
	name = "snowball",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "String processing language for creating stemming algorithms",
	website = "https://snowballstem.org/",
	git = "https://github.com/snowballstem/snowball",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Martin Porter, Richard Boulton, Olly Betts and the Snowball contributors",
		website = "https://snowballstem.org/",
	},
	sub_packages = { "main", "libstemmer", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "snowball", "stemwords" },
		libstemmer = {},
		dev = {},
	},
	sub_provides = {
		main = {},
		libstemmer = { "libstemmer.so" },
		dev = {},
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
			commands = { "snowball" },
			hints = { dnf = "snowball", pacman = "snowball", apt = "snowball" },
		},
		libstemmer = {
			libs = { "libstemmer.so.0" },
			hints = { dnf = "libstemmer", pacman = "libstemmer", apt = "libstemmer0d" },
		},
	},
	tags = { "c", "library", "stemming", "search", "compiler" },
	sources = {
		{
			url = "https://github.com/snowballstem/snowball/archive/v" .. version .. "/snowball-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
		{ path = "patches/0001-Make-libstemmer-a-shared-library.patch" },
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/patch",
					-- libstemmer/mkalgorithms.pl and mkmodules.pl.
					"zoi:@core/perl",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@main/snowball:libstemmer",
				},
			},
			libstemmer = {
				required = {
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@main/snowball:libstemmer",
				},
			},
		},
	},
})

local src = "snowball-" .. version

function prepare()
	once.run("prepared", function()
		sh.run([[cd "$SRC" && patch -Np1 -i ../0001-Make-libstemmer-a-shared-library.patch]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		sh.run([[make -C "$SRC" -j"$(nproc)"]], { SRC = src })
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Upstream has no install target; staged as Arch Linux installs it.
	sh.run(
		[[
		cd "$SRC"
		install -D snowball stemwords -t "$ROOT/usr/bin"
		install -Dm644 include/libstemmer.h -t "$ROOT/usr/include"
		install -Dm644 libstemmer.so.0 "$ROOT/usr/lib/libstemmer.so.0.0.0"
		ln -s libstemmer.so.0.0.0 "$ROOT/usr/lib/libstemmer.so.0"
		ln -s libstemmer.so.0 "$ROOT/usr/lib/libstemmer.so"
	]],
		{ SRC = src }
	)
	if sub == "main" then
		files.keep({ "usr/bin" })
	elseif sub == "libstemmer" then
		files.keep({ "usr/lib/libstemmer.so.0", "usr/lib/libstemmer.so.0.0.0" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/libstemmer.so" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			export LD_LIBRARY_PATH="$SRC"
			test "$(echo connected | "$ROOT/usr/bin/stemwords" -l english)" = connect
			test "$(echo laufenden | "$ROOT/usr/bin/stemwords" -l german)" = laufend
			{ "$ROOT/usr/bin/snowball" 2>&1 || true; } | grep -qi 'usage'
		]],
		libstemmer = [[
			readelf -d "$ROOT/usr/lib/libstemmer.so.0.0.0" | grep -q 'SONAME.*libstemmer.so.0'
			nm -D --defined-only "$ROOT/usr/lib/libstemmer.so.0.0.0" | grep -qE ' sb_stemmer_new(@|$)'
		]],
		dev = [[
			test -f "$ROOT/usr/include/libstemmer.h"
			test -L "$ROOT/usr/lib/libstemmer.so"
		]],
	}
	sh.run(checks[sub], { SRC = src })
	return true
end

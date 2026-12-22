local version = ZOI.VERSION or "2.11.92"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (GitHub release asset, the same file as on
-- SourceForge, with its generated configure script and the language model
-- text); the hash matches Fedora's sources file and Alpine Linux's
-- APKBUILD (sha512). Upstream signs nothing (Arch Linux builds the git
-- tag). Upstream marks its 2.11.9x releases as development snapshots of
-- the next stable series; Fedora and Alpine Linux ship them, and nobody
-- publishes a hash of the 2.10.3 release tarball.
local sha512 =
	"b0b355469f6aeb85c72bed7df38ea033459032ab1a3d8686dd7cb4ed60f1091a5d962c6e5055e420e739f3ddd5bfc17de0e8b66ac541233107ddcfe46412ecf5"

-- libpinyin, the sentence-based Chinese Pinyin input method library, and
-- libzhuyin, its Zhuyin (Bopomofo) counterpart, as Arch Linux and Fedora
-- build them: user data in Kyoto Cabinet (@main/kyotocabinet), the
-- binary language model generated at build time from the model text in
-- the tarball, without static libraries (as Fedora). IBus's Pinyin
-- engine (@main/ibus-libpinyin) is built on it. Upstream's tests run in
-- test(), as Fedora's %check and Alpine Linux's check() run them.
-- Split into main (the libraries, the model data, the data tools and
-- their manual pages; Fedora splits these into libpinyin, -data, -tools
-- and libzhuyin) and dev (headers, .so links and pkg-config files; Arch
-- keeps them in the one package).

metadata({
	name = "libpinyin",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library to deal with pinyin",
	website = "https://github.com/libpinyin/libpinyin",
	git = "https://github.com/libpinyin/libpinyin",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Peng Wu and the libpinyin contributors",
		website = "https://github.com/libpinyin/libpinyin",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "gen_binary_files", "gen_unigram", "import_interpolation" },
		dev = {},
	},
	sub_provides = {
		main = { "libpinyin.so", "libzhuyin.so" },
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
			libs = { "libpinyin.so.15", "libzhuyin.so.15" },
			hints = { dnf = "libpinyin", pacman = "libpinyin", apt = "libpinyin15" },
		},
	},
	tags = { "c++", "library", "input-method", "i18n", "chinese" },
	sources = {
		{
			url = "https://github.com/libpinyin/libpinyin/releases/download/v"
				.. version
				.. "/libpinyin-"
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
					"zoi:@core/gcc",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@main/kyotocabinet:dev",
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
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@main/kyotocabinet",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/kyotocabinet:dev",
					"zoi:@main/libpinyin",
				},
			},
		},
	},
})

local src = "libpinyin-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libpinyin.so",
	"usr/lib/libzhuyin.so",
	"usr/lib/pkgconfig",
}

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--disable-static",
			"--with-dbm=KyotoCabinet",
			"--enable-libzhuyin",
		})
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[find "$ROOT/usr/lib" -name '*.la' -delete]])
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (as Fedora's %check), then the staged libraries
		-- and the generated model.
		main = [[
			make -C "$SRC" check
			set -- "$ROOT"/usr/lib/libpinyin.so.*
			readelf -d "$1" | grep -q 'libkyotocabinet\.so'
			set -- "$ROOT"/usr/lib/libzhuyin.so.*
			test -e "$1"
			test -s "$ROOT/usr/lib/libpinyin/data/gb_char.bin"
			test -s "$ROOT/usr/lib/libpinyin/data/phrase_index.bin"
			test -x "$ROOT/usr/bin/gen_binary_files"
		]],
		dev = [[
			test -f "$ROOT/usr/include/libpinyin-$VER/pinyin.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libpinyin)" = "$VER"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --variable=pkgdatadir libpinyin)" = /usr/lib/libpinyin
			pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --exists libzhuyin
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end

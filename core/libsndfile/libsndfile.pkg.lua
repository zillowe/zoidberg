local version = ZOI.VERSION or "1.2.2"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The hash matches Gentoo's Manifest and Arch Linux's sha512sums; the release
-- is also checked against its signature.
local sha512 =
	"a6e3ea3ac5d91befaa99f6a31a3fac44e7b7c11f1de4698167317a461d5a19a2651d47486a920b34400f18367b4f6173bf0c1c9ba80eb682cece1b5beee352a0"
-- Release signing keys Arch Linux lists: David Seifert (who signed 1.2.2) and
-- Erik de Castro Lopo. Arch's third, evpobr's, is bound with SHA-1 self-
-- signatures, which Zoi's verifier refuses.
local signing_keys = {
	"31D95CAB6D80D262244A1750A47620E801E47E95",
	"6A91A5CF22C24C99A35E013FCFDCF91FB242ACED",
}

-- As Rocky Linux's libsndfile, libsndfile-utils and libsndfile-devel, with
-- every format (FLAC, Ogg Vorbis, Opus and MP3 through LAME and mpg123).
-- patches/ holds the security fixes both carry: CVE-2022-33065 (Arch Linux),
-- CVE-2024-50612 and CVE-2026-37555 (Rocky Linux); and upstream's fix of the
-- Opus test margins for libopus 1.6, backported (test-only). Without Rocky's
-- SQLite, which only upstream's uninstalled regression tool uses, and its
-- system-GSM patch (the bundled GSM 6.10 codec stays).

metadata({
	name = "libsndfile",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library for reading and writing files of sampled audio",
	website = "https://libsndfile.github.io/libsndfile/",
	git = "https://github.com/libsndfile/libsndfile",
	-- As Arch Linux (Rocky Linux names its option of version 3 too).
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Erik de Castro Lopo and the libsndfile contributors",
		website = "https://libsndfile.github.io/libsndfile/",
	},
	-- main: libsndfile.so.1
	-- utils: the sndfile-* programs (convert, play, inspect)
	-- dev: its headers, libsndfile.so, pkg-config file and documentation
	sub_packages = { "main", "utils", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		utils = {
			"sndfile-cmp",
			"sndfile-concat",
			"sndfile-convert",
			"sndfile-deinterleave",
			"sndfile-info",
			"sndfile-interleave",
			"sndfile-metadata-get",
			"sndfile-metadata-set",
			"sndfile-play",
			"sndfile-salvage",
		},
		dev = {},
	},
	sub_provides = {
		main = { "libsndfile.so" },
		utils = {},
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
			libs = { "libsndfile.so.1" },
			hints = { dnf = "libsndfile", pacman = "libsndfile", apt = "libsndfile1" },
		},
		utils = {
			commands = { "sndfile-info" },
			hints = { dnf = "libsndfile-utils", pacman = "libsndfile", apt = "sndfile-programs" },
		},
	},
	tags = { "c", "library", "cli", "audio" },
	sources = {
		{
			url = "https://github.com/libsndfile/libsndfile/releases/download/" .. version .. "/libsndfile-" .. version .. ".tar.xz",
			sha512 = sha512,
			sig = ".asc",
			keys = signing_keys,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/alsa/lib:dev",
					"zoi:@core/flac:dev",
					"zoi:@core/gcc",
					"zoi:@core/lame:dev",
					"zoi:@core/libogg:dev",
					"zoi:@core/libvorbis:dev",
					"zoi:@core/make",
					"zoi:@core/mpg123:dev",
					"zoi:@core/opus:dev",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					-- the build's generated sources
					"zoi:@core/python",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/flac:libs",
					"zoi:@core/glibc",
					"zoi:@core/lame:libs",
					"zoi:@core/libogg",
					"zoi:@core/libvorbis",
					"zoi:@core/mpg123:libs",
					"zoi:@core/opus",
				},
			},
			utils = {
				required = {
					"zoi:@core/alsa/lib",
					"zoi:@core/glibc",
					"zoi:@core/libsndfile",
				},
			},
			-- sndfile.pc requires the codecs' files
			dev = {
				required = {
					"zoi:@core/flac:dev",
					"zoi:@core/libogg:dev",
					"zoi:@core/libsndfile",
					"zoi:@core/libvorbis:dev",
					"zoi:@core/mpg123:dev",
					"zoi:@core/opus:dev",
				},
			},
		},
	},
})

local src = "libsndfile-" .. version

function prepare()
	once.run("prepared", function()
		sh.run([[
			for p in "$PKGLUADIR"/patches/*.patch; do
				patch -d "$SRC" -Np1 -i "$p"
			done
		]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		-- C17: the bundled ALAC codec names a type bool, a keyword in C23,
		-- GCC 15's default (Arch Linux's CMake build sets an older
		-- standard itself).
		sh.run(
			[[
			export CFLAGS="${CFLAGS:-} -std=gnu17"
			cd "$SRC"
			./configure --prefix=/usr --disable-static --disable-sqlite --enable-alsa \
				--enable-external-libs --enable-mpeg
		]],
			{ SRC = src }
		)
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole, then each sub-package keeps its files (as Rocky
	-- Linux's %files lists them); no libtool archives.
	autotools.install(src)
	files.remove({ "usr/lib/*.la" })
	if sub == "main" then
		files.keep({ "usr/lib/libsndfile.so.*" })
	elseif sub == "utils" then
		files.keep({ "usr/bin", "usr/share/man/man1" })
	elseif sub == "dev" then
		files.remove({ "usr/lib/libsndfile.so.*", "usr/bin", "usr/share/man/man1" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			LD_LIBRARY_PATH="$PWD/$SRC/src/.libs" make -C "$SRC" check
			test -e "$ROOT/usr/lib/libsndfile.so.1"
		]],
		dev = [[
			test -f "$ROOT/usr/include/sndfile.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" sndfile
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end

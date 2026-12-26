local version = ZOI.VERSION or "3.1.0"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The hash matches Alpine Linux's APKBUILD (sha512) for upstream's .tar.gz
-- release (Arch Linux uses the .tar.lzma of the same release). Upstream
-- publishes no signature.
local sha512 =
	"3fba925fb07b28183f3bf3abe31c13915cb8c3fdd2a7c567819ab912a61463fd5769c4644faa3a114bd68ed7cd51d6fbf5304ab83a02f1004ae34fb93a748fbb"

-- As Arch Linux builds it: its format-security fix (patches/, from its
-- repository), autotools regenerated (xz instead of the dropped lzma dist
-- format), --as-needed, with upstream's tests. Split:
--   main:  libbs2b.so.0
--   dev:   the headers, libbs2b.so and the pkg-config file
--   utils: bs2bconvert and bs2bstream (libsndfile)
-- core/ffmpeg links it (--enable-libbs2b).

metadata({
	name = "libbs2b",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Bauer stereophonic-to-binaural DSP library",
	website = "https://bs2b.sourceforge.net/",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Boris Mikhaylov",
		website = "https://bs2b.sourceforge.net/",
	},
	sub_packages = { "main", "dev", "utils" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		utils = { "bs2bconvert", "bs2bstream" },
	},
	sub_provides = {
		main = { "libbs2b.so" },
		dev = {},
		utils = {},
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
			libs = { "libbs2b.so.0" },
			hints = { dnf = "libbs2b", pacman = "libbs2b", apt = "libbs2b0" },
		},
	},
	tags = { "c", "library", "cli", "audio", "dsp" },
	sources = {
		{
			-- SourceForge often sends CI another file.
			url = {
				"https://downloads.sourceforge.net/sourceforge/bs2b/libbs2b-" .. version .. ".tar.gz",
				"https://distfiles.macports.org/libbs2b/libbs2b-" .. version .. ".tar.gz",
			},
			sha512 = sha512,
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
					"zoi:@core/libsndfile:dev",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@core/libbs2b",
				},
			},
			utils = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/libbs2b",
					"zoi:@core/libsndfile",
				},
			},
		},
	},
})

local src = "libbs2b-" .. version

function prepare()
	once.run("prepared", function()
		sh.run([[
			patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/formatsecurity.patch"
			sed -i 's/dist-lzma/dist-xz/g' "$SRC/configure.ac"
			cd "$SRC" && autoreconf -fvi
		]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-static" })
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole, then each sub-package keeps its files; no libtool
	-- archives.
	autotools.install(src)
	files.remove({ "usr/lib/*.la" })
	if sub == "main" then
		files.keep({ "usr/lib/libbs2b.so.*" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/libbs2b.so", "usr/lib/pkgconfig" })
	elseif sub == "utils" then
		files.keep({ "usr/bin" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			make -C "$SRC" check
			test -e "$ROOT/usr/lib/libbs2b.so.0"
		]],
		dev = [[
			test -f "$ROOT/usr/include/bs2b/bs2b.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" libbs2b
		]],
		utils = [[
			readelf -d "$ROOT/usr/bin/bs2bconvert" | grep -q 'libsndfile'
			LD_LIBRARY_PATH="$PWD/$SRC/src/.libs" "$ROOT/usr/bin/bs2bconvert" -h 2>&1 | grep -qi 'bs2b'
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src })
	end
	return true
end

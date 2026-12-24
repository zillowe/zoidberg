local version = ZOI.VERSION or "1.34.1"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Arch Linux's sha512sums. The release is signed by Thomas Orgis,
-- mpg123's maintainer (D021FF8ECF4BE09719D61A27231C4CBC60D5CAFE, listed by
-- Arch Linux), and gpg verified it when the hash was recorded; his key is
-- bound with SHA-1 self-signatures, which Zoi's verifier refuses, so the
-- pinned hash is the trust anchor.
local sha512 =
	"d821f0ee0954ef2ad0d0d275b738fb61b7a3f3d53727ac0f372633ef685c1e6d01cf30289faa5073d8ca2762a3a2b3e6ee3b783aa3a975ad72e88dfbff0fc475"

-- As Rocky Linux's mpg123, mpg123-libs and mpg123-devel. Audio output is ALSA
-- (the default) and OSS; the PulseAudio and JACK output modules come with the
-- desktop sound stack (PulseAudio itself needs libsndfile, which needs this
-- library).

metadata({
	name = "mpg123",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "MPEG audio decoder and player, with its decoding and output libraries",
	website = "https://mpg123.de/",
	git = "https://sourceforge.net/p/mpg123/mpg123/",
	license = "LGPL-2.1-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Thomas Orgis, Michael Hipp and the mpg123 contributors",
		website = "https://mpg123.de/",
	},
	-- main: the mpg123, out123, mpg123-id3dump and mpg123-strip programs, and
	-- the ALSA and OSS output modules
	-- libs: libmpg123, libout123 and libsyn123
	-- dev: their headers, .so links and pkg-config files
	sub_packages = { "main", "libs", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "mpg123", "mpg123-id3dump", "mpg123-strip", "out123" },
		libs = {},
		dev = {},
	},
	sub_provides = {
		main = {},
		libs = { "libmpg123.so", "libout123.so", "libsyn123.so" },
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
			commands = { "mpg123" },
			hints = { dnf = "mpg123", pacman = "mpg123", apt = "mpg123" },
		},
		libs = {
			libs = { "libmpg123.so.0", "libout123.so.0", "libsyn123.so.0" },
			hints = { dnf = "mpg123-libs", pacman = "mpg123", apt = "libmpg123-0t64" },
		},
	},
	tags = {
		"c",
		"library",
		"cli",
		"audio",
		"codec",
		"mp3",
	},
	sources = {
		{
			url = {
				"https://downloads.sourceforge.net/sourceforge/mpg123/mpg123-" .. version .. ".tar.bz2",
				"https://www.mpg123.de/download/mpg123-" .. version .. ".tar.bz2",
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
					"zoi:@core/alsa/lib:dev",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/alsa/lib",
					"zoi:@core/glibc",
					"zoi:@core/mpg123:libs",
				},
			},
			libs = {
				required = {
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@core/mpg123:libs",
				},
			},
		},
	},
})

local src = "mpg123-" .. version

function build()
	once.run("built", function()
		-- As Rocky Linux: output modules, ALSA by default; as Arch Linux,
		-- the integer decoder's higher quality.
		autotools.configure(src, {
			"--disable-static",
			"--enable-int-quality",
			"--enable-modules=yes",
			"--with-default-audio=alsa",
			"--with-audio=alsa,oss",
		})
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
		files.keep({ "usr/bin", "usr/lib/mpg123", "usr/share/man/man1" })
	elseif sub == "libs" then
		files.keep({ "usr/lib/lib*123.so.*" })
	elseif sub == "dev" then
		files.remove({ "usr/bin", "usr/lib/mpg123", "usr/share/man/man1", "usr/lib/lib*123.so.*" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	-- Upstream's tests, once, with the libraries.
	if sub == "libs" then
		sh.run([[make -C "$SRC" check]], { SRC = src })
	end
	local checks = {
		main = [[
			LD_LIBRARY_PATH="$PWD/$SRC/src/libmpg123/.libs:$PWD/$SRC/src/libout123/.libs:$PWD/$SRC/src/libsyn123/.libs" \
				"$ROOT/usr/bin/mpg123" --version | grep -F "$VER"
			ls "$ROOT"/usr/lib/mpg123/output_alsa.so "$ROOT"/usr/lib/mpg123/output_oss.so
		]],
		dev = [[
			test -f "$ROOT/usr/include/mpg123.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" libmpg123 libout123 libsyn123
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end

local version = ZOI.VERSION or "4.0"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream publishes no signature. The hash was computed from the download,
-- which matches Arch Linux's b2sums (Gentoo had not reached 4.0).
local sha512 =
	"70fa51fe84dd499d171ebf6c05ec82399eb8b0148fb4c08470a61efe9cf826474132ee98166dc63ee5c3646b2c8e955680e4306dd26f590b7810732ab486dd8b"

-- As Rocky Linux's lame, lame-libs and lame-devel, with Arch Linux's two
-- patches for 4.0 (patches/): a symbol missing from the library's export list,
-- and quality settings clamped for CBR and ABR. Its assembly is i386-only, so
-- neither NASM nor Rocky's no-executable-stack patch matters on x86_64.

metadata({
	name = "lame",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "MP3 encoder (LAME Ain't an MP3 Encoder) and its library",
	website = "https://lame.sourceforge.io/",
	git = "https://sourceforge.net/p/lame/svn/",
	-- As Rocky Linux; its COPYING is the LGPL.
	license = "LGPL-2.0-or-later AND LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The LAME project",
		website = "https://lame.sourceforge.io/",
	},
	-- main: the lame and mp3rtp programs, with the user documentation
	-- libs: libmp3lame.so.0
	-- dev: its headers and libmp3lame.so
	sub_packages = { "main", "libs", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "lame", "mp3rtp" },
		libs = {},
		dev = {},
	},
	sub_provides = {
		main = {},
		libs = { "libmp3lame.so" },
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
			commands = { "lame" },
			hints = { dnf = "lame", pacman = "lame", apt = "lame" },
		},
		libs = {
			libs = { "libmp3lame.so.0" },
			hints = { dnf = "lame-libs", pacman = "lame", apt = "libmp3lame0" },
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
			url = "https://downloads.sourceforge.net/project/lame/lame/" .. version .. "/lame-" .. version .. ".tar.gz",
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
					-- its MP3 decoder (lame 4.0 uses the system libmpg123)
					"zoi:@core/mpg123:dev",
					"zoi:@core/ncurses",
					"zoi:@core/patch",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/lame:libs",
					"zoi:@core/ncurses",
				},
			},
			libs = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/mpg123:libs",
				},
			},
			dev = {
				required = {
					"zoi:@core/lame:libs",
				},
			},
		},
	},
})

local src = "lame-" .. version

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
		-- As Arch Linux: older C the newest compilers refuse by default.
		sh.run([[echo "-Wno-implicit-function-declaration -Wno-incompatible-pointer-types" > .extra-cflags]])
		sh.run(
			[[
			export CFLAGS="${CFLAGS:-} $(cat .extra-cflags)"
			cd "$SRC"
			# Without --enable-dynamic-frontends the programs are linked with
			# libtool's -static, which leaves the build directory in their
			# run path.
			./configure --prefix=/usr --disable-static --enable-mp3rtp --enable-dynamic-frontends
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
		files.keep({ "usr/bin", "usr/share/man/man1", "usr/share/doc" })
	elseif sub == "libs" then
		files.keep({ "usr/lib/libmp3lame.so.*" })
	elseif sub == "dev" then
		files.remove({ "usr/bin", "usr/share/man/man1", "usr/share/doc", "usr/lib/libmp3lame.so.*" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			# Upstream's test: encode its test sound and compare (as Arch Linux).
			make -C "$SRC" test
			# Installed, they find the library in /usr/lib: it is in libs, which
			# is not staged here, so it comes from the build.
			for p in lame mp3rtp; do
				readelf -d "$ROOT/usr/bin/$p" | grep 'NEEDED.*libmp3lame\.so\.0'
			done
			LD_LIBRARY_PATH="$PWD/$SRC/libmp3lame/.libs" "$ROOT/usr/bin/lame" --version | grep -F "$VER"
			if readelf -d "$ROOT"/usr/bin/* | grep -E 'R(UN)?PATH.*zoi-build'; then exit 1; fi
		]],
		dev = [[
			test -f "$ROOT/usr/include/lame/lame.h"
			test -L "$ROOT/usr/lib/libmp3lame.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end

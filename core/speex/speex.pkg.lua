local version = ZOI.VERSION or "1.2.1"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The hash matches Gentoo's Manifest. Upstream publishes no signature.
local sha512 =
	"52e00300df82e1c7fb527b245af02b99a1f37faef74d004b7cd981052f1aa22a412cb18f5c7a5618df4c958f727c97eb7385beec99d68548d5b02e76192d4e0a"

-- As Rocky Linux's speex, speex-devel and speex-tools.

metadata({
	name = "speex",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Speech codec (superseded by Opus, still read by older software)",
	website = "https://www.speex.org/",
	git = "https://gitlab.xiph.org/xiph/speex",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Jean-Marc Valin and the Xiph.Org Foundation",
		website = "https://www.speex.org/",
	},
	-- main: libspeex.so.1
	-- dev: its headers, libspeex.so and pkg-config file
	-- tools: speexenc and speexdec
	sub_packages = { "main", "dev", "tools" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		tools = { "speexdec", "speexenc" },
	},
	sub_provides = {
		main = { "libspeex.so" },
		dev = {},
		tools = {},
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
			libs = { "libspeex.so.1" },
			hints = { dnf = "speex", pacman = "speex", apt = "libspeex1" },
		},
		tools = {
			commands = { "speexenc" },
			hints = { dnf = "speex-tools", pacman = "speex", apt = "speex" },
		},
	},
	tags = {
		"c",
		"library",
		"audio",
		"codec",
		"xiph",
	},
	sources = {
		{
			url = "https://downloads.xiph.org/releases/speex/speex-" .. version .. ".tar.gz",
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
					"zoi:@core/libogg:dev",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/speexdsp:dev",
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
					"zoi:@core/speex",
				},
			},
			tools = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/libogg",
					"zoi:@core/speex",
					"zoi:@core/speexdsp",
				},
			},
		},
	},
})

local src = "speex-" .. version

function build()
	once.run("built", function()
		-- As Arch Linux and Rocky Linux: with the speexenc and speexdec
		-- programs.
		autotools.configure(src, { "--disable-static", "--enable-binaries" })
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
		files.keep({ "usr/lib/libspeex.so.*" })
	elseif sub == "tools" then
		files.keep({ "usr/bin", "usr/share/man/man1" })
	elseif sub == "dev" then
		files.remove({ "usr/lib/libspeex.so.*", "usr/bin", "usr/share/man/man1" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			LD_LIBRARY_PATH="$PWD/$SRC/libspeex/.libs" make -C "$SRC" check
			test -e "$ROOT/usr/lib/libspeex.so.1"
		]],
		dev = [[
			test -f "$ROOT/usr/include/speex/speex.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" speex
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end

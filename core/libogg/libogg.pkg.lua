local version = ZOI.VERSION or "1.3.6"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The hash matches Gentoo's Manifest. Upstream publishes no signature.
local sha512 =
	"2168548e57e23fadca4aa66351214b23d699bc3aa47f5d065f8b583a3fe85c99333014a6aa38e4021b0e3750115b88258a6c00cac1e1496cdee5f12cdc633814"

-- As Rocky Linux's libogg and libogg-devel.

metadata({
	name = "libogg",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Ogg bitstream and framing library",
	website = "https://www.xiph.org/ogg/",
	git = "https://gitlab.xiph.org/xiph/ogg",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Xiph.Org Foundation",
		website = "https://www.xiph.org/",
	},
	-- main: libogg.so.0
	-- dev: its headers, libogg.so, pkg-config file, ogg.m4 and documentation
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libogg.so" },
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
			libs = { "libogg.so.0" },
			hints = { dnf = "libogg", pacman = "libogg", apt = "libogg0" },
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
			url = "https://downloads.xiph.org/releases/ogg/libogg-" .. version .. ".tar.xz",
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
					"zoi:@core/libogg",
				},
			},
		},
	},
})

local src = "libogg-" .. version

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-static" })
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
		files.keep({ "usr/lib/libogg.so.*" })
	elseif sub == "dev" then
		files.remove({ "usr/lib/libogg.so.*" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			LD_LIBRARY_PATH="$PWD/$SRC/src/.libs" make -C "$SRC" check
			test -e "$ROOT/usr/lib/libogg.so.0"
		]],
		dev = [[
			test -f "$ROOT/usr/include/ogg/ogg.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" ogg
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end

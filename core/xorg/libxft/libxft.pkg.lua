local version = ZOI.VERSION or "2.3.9"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Arch Linux's sha512sums; the release is also checked against its
-- signature.
local sha512 =
	"493e4475c0eeab04a510819446eaa871ba9e1695e42d05bb7791d2ed59f7faff31e910dae95efa4b0ac4a7a2da38614b5740a4ca9388134bea80d348e9ad57e5"
-- Thomas E. Dickey, who signed this release (listed by Arch Linux).
local signing_keys = {
	"19882D92DDA4C400C22C0D56CC2AF4472167BE03",
}

-- As Arch Linux.
-- Split as Rocky Linux splits X.Org libraries: main has the shared
-- libraries, dev the headers, .so links, pkg-config files, API manual pages
-- and specifications.

metadata({
	name = "libxft",
	repo = "core/xorg",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "FreeType-based font drawing library for X",
	website = "https://gitlab.freedesktop.org/xorg/lib/libxft",
	git = "https://gitlab.freedesktop.org/xorg/lib/libxft",
	license = "HPND-sell-variant",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The X.Org Foundation",
		website = "https://www.x.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libXft.so" },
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
			libs = { "libXft.so.2" },
			hints = { dnf = "libXft", pacman = "libxft" },
		},
	},
	tags = { "c", "library", "x11", "xorg", "font", "text" },
	sources = {
		{
			url = "https://xorg.freedesktop.org/releases/individual/lib/libXft-" .. version .. ".tar.xz",
			sha512 = sha512,
			sig = ".sig",
			keys = signing_keys,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/fontconfig",
					"zoi:@core/freetype2",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxrender:dev",
					"zoi:@core/xorg/util-macros",
					"zoi:@core/xorg/xorgproto",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/fontconfig",
					"zoi:@core/freetype2",
					"zoi:@core/glibc",
					"zoi:@core/xorg/libx11",
					"zoi:@core/xorg/libxrender",
				},
			},
			dev = {
				required = {
					"zoi:@core/fontconfig",
					"zoi:@core/freetype2",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxft",
					"zoi:@core/xorg/libxrender:dev",
					"zoi:@core/xorg/xorgproto",
				},
			},
		},
	},
})

local src = "libXft-" .. version

function build()
	once.run("built", function()
		autotools.configure(src, { "--sysconfdir=/etc", "--disable-static" })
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
		files.keep({ "usr/lib/libXft.so.*" })
	elseif sub == "dev" then
		files.remove({ "usr/lib/libXft.so.*" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			make -C "$SRC" check
			test -e "$ROOT/usr/lib/libXft.so.2"
		]],
		dev = [[
			test -f "$ROOT/usr/include/X11/Xft/Xft.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" xft
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src })
	end
	return true
end

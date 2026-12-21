local version = ZOI.VERSION or "1.2.3"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Arch Linux's sha512sums; the release is also checked against its
-- signature.
local sha512 =
	"385dbc87bd4e0d306a1cad6b317d8431494cd2a381766bc3f9e6b7f488ff41ee1f4f25e756421f6a2b5681976d7da0108cea6305f7a34f7105d861cb6c1ae854"
-- Alan Coopersmith, who signs X.Org releases (listed by Arch Linux).
local signing_keys = {
	"3AB285232C46AE43D8E192F4DAB0F78EA6E7E2D2",
}

-- As Arch Linux.
-- Split as Rocky Linux splits X.Org libraries: main has the shared
-- libraries, dev the headers, .so links, pkg-config files, API manual pages
-- and specifications.

metadata({
	name = "libxres",
	repo = "core/xorg",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "X11 Resource extension library",
	website = "https://gitlab.freedesktop.org/xorg/lib/libxres",
	git = "https://gitlab.freedesktop.org/xorg/lib/libxres",
	license = "X11",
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
		main = { "libXRes.so" },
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
			libs = { "libXRes.so.1" },
			hints = { dnf = "libXres", pacman = "libxres" },
		},
	},
	tags = { "c", "library", "x11", "xorg", "extension" },
	sources = {
		{
			url = "https://xorg.freedesktop.org/releases/individual/lib/libXres-" .. version .. ".tar.xz",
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
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/xorg/libxext:dev",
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
					"zoi:@core/glibc",
					"zoi:@core/xorg/libx11",
					"zoi:@core/xorg/libxext",
				},
			},
			dev = {
				required = {
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxext:dev",
					"zoi:@core/xorg/libxres",
					"zoi:@core/xorg/xorgproto",
				},
			},
		},
	},
})

local src = "libXres-" .. version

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
		files.keep({ "usr/lib/libXRes.so.*" })
	elseif sub == "dev" then
		files.remove({ "usr/lib/libXRes.so.*" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			make -C "$SRC" check
			test -e "$ROOT/usr/lib/libXRes.so.1"
		]],
		dev = [[
			test -f "$ROOT/usr/include/X11/extensions/XRes.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" xres
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src })
	end
	return true
end

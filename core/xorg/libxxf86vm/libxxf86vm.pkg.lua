local version = ZOI.VERSION or "1.1.7"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Arch Linux's sha512sums; the release is also checked against its
-- signature.
local sha512 =
	"d1051c9698a884d86e5beb00d5ee148d2b5ded7fd05168861f722b89643ad9b7f7d220f0cbb64b290a69faf9a6630181533aaddb01c9c68b46f1e5625030f094"
-- Alan Coopersmith, who signs X.Org releases (listed by Arch Linux).
local signing_keys = {
	"3AB285232C46AE43D8E192F4DAB0F78EA6E7E2D2",
}

-- As Arch Linux.
-- Split as Rocky Linux splits X.Org libraries: main has the shared
-- libraries, dev the headers, .so links, pkg-config files, API manual pages
-- and specifications.

metadata({
	name = "libxxf86vm",
	repo = "core/xorg",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "X11 XFree86 video mode extension library",
	website = "https://gitlab.freedesktop.org/xorg/lib/libxxf86vm",
	git = "https://gitlab.freedesktop.org/xorg/lib/libxxf86vm",
	license = "X11-distribute-modifications-variant",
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
		main = { "libXxf86vm.so" },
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
			libs = { "libXxf86vm.so.1" },
			hints = { dnf = "libXxf86vm", pacman = "libxxf86vm" },
		},
	},
	tags = { "c", "library", "x11", "xorg", "extension", "video" },
	sources = {
		{
			url = "https://xorg.freedesktop.org/releases/individual/lib/libXxf86vm-" .. version .. ".tar.xz",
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
					"zoi:@core/xorg/libxxf86vm",
					"zoi:@core/xorg/xorgproto",
				},
			},
		},
	},
})

local src = "libXxf86vm-" .. version

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-static" })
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
		files.keep({ "usr/lib/libXxf86vm.so.*" })
	elseif sub == "dev" then
		files.remove({ "usr/lib/libXxf86vm.so.*" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			make -C "$SRC" check
			test -e "$ROOT/usr/lib/libXxf86vm.so.1"
		]],
		dev = [[
			test -f "$ROOT/usr/include/X11/extensions/xf86vmode.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" xxf86vm
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src })
	end
	return true
end

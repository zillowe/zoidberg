local version = ZOI.VERSION or "0.1.6"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Arch Linux's sha512sums; the release is also checked against its
-- signature.
local sha512 =
	"5cdf2f942e3aad9662456cf6b5c2be2ff1837d73348046f6d8b72aeabf005c481a5f00ee169d9ccd18878697cb1744f0b274d0caa85955979c8e4f92d2cc3f72"
-- Alan Coopersmith, who signs X.Org releases (listed by Arch Linux).
local signing_keys = {
	"3AB285232C46AE43D8E192F4DAB0F78EA6E7E2D2",
}

-- As Arch Linux.
-- Split as Rocky Linux splits X.Org libraries: main has the shared
-- libraries, dev the headers, .so links, pkg-config files, API manual pages
-- and specifications.

metadata({
	name = "xcb-util-cursor",
	repo = "core/xorg",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "XCB cursor library (a port of libXcursor)",
	website = "https://gitlab.freedesktop.org/xorg/lib/libxcb-cursor",
	git = "https://gitlab.freedesktop.org/xorg/lib/libxcb-cursor",
	license = "MIT",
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
		main = { "libxcb-cursor.so" },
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
			libs = { "libxcb-cursor.so.0" },
			hints = { dnf = "xcb-util-cursor", pacman = "xcb-util-cursor" },
		},
	},
	tags = { "c", "library", "x11", "xorg", "xcb", "cursor" },
	sources = {
		{
			url = "https://xorg.freedesktop.org/releases/individual/lib/xcb-util-cursor-" .. version .. ".tar.xz",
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
					"zoi:@core/gperf",
					"zoi:@core/m4",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/sed",
					"zoi:@core/xorg/libxcb:dev",
					"zoi:@core/xorg/util-macros",
					"zoi:@core/xorg/xcb-util-image:dev",
					"zoi:@core/xorg/xcb-util-renderutil:dev",
					"zoi:@core/xorg/xcb-util:dev",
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
					"zoi:@core/xorg/libxcb",
					"zoi:@core/xorg/xcb-util",
					"zoi:@core/xorg/xcb-util-image",
					"zoi:@core/xorg/xcb-util-renderutil",
				},
			},
			dev = {
				required = {
					"zoi:@core/xorg/libxcb:dev",
					"zoi:@core/xorg/xcb-util-cursor",
					-- Its .pc files require these.
					"zoi:@core/xorg/xcb-util-image:dev",
					"zoi:@core/xorg/xcb-util-renderutil:dev",
				},
			},
		},
	},
})

local src = "xcb-util-cursor-" .. version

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
		files.keep({ "usr/lib/libxcb-cursor.so.*" })
	elseif sub == "dev" then
		files.remove({ "usr/lib/libxcb-cursor.so.*" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			make -C "$SRC" check
			test -e "$ROOT/usr/lib/libxcb-cursor.so.0"
		]],
		dev = [[
			test -f "$ROOT/usr/include/xcb/xcb_cursor.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" xcb-cursor
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src })
	end
	return true
end

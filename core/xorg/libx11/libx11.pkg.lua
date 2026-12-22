local version = ZOI.VERSION or "1.8.14"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Alpine Linux's sha512sums (Arch Linux builds the signed git tag
-- instead); the release is also checked against its signature, made with
-- the key Arch Linux lists for the tag.
local sha512 =
	"4d61596d06235791d6afab823d0457dc42d2769717eb80d4c7e5bc825bb08db6fae46a75561547c679b5f892f24ebd0e1129b60bd4a574f7d1edb3cbfc91df0c"
-- Alan Coopersmith, who signs X.Org releases (listed by Arch Linux).
local signing_keys = {
	"3AB285232C46AE43D8E192F4DAB0F78EA6E7E2D2",
}

-- As Arch Linux (without the XFree86-Bigfont extension), from the release
-- tarball instead of the git tag, so autoreconf is not run. main also keeps the
-- locale data and error database in /usr/share/X11.
-- Split as Rocky Linux splits X.Org libraries: main has the shared
-- libraries, dev the headers, .so links, pkg-config files, API manual pages
-- and specifications.

metadata({
	name = "libx11",
	repo = "core/xorg",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "X11 client-side library",
	website = "https://gitlab.freedesktop.org/xorg/lib/libx11",
	git = "https://gitlab.freedesktop.org/xorg/lib/libx11",
	license = "MIT AND X11",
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
		main = { "libX11.so", "libX11-xcb.so" },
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
			libs = { "libX11.so.6", "libX11-xcb.so.1" },
			hints = { dnf = "libX11", pacman = "libx11" },
		},
	},
	tags = { "c", "library", "x11", "xorg", "xlib" },
	sources = {
		{
			url = "https://xorg.freedesktop.org/releases/individual/lib/libX11-" .. version .. ".tar.xz",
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
					"zoi:@core/sed",
					"zoi:@core/xorg/libxcb:dev",
					"zoi:@core/xorg/util-macros",
					"zoi:@core/xorg/xorgproto",
					"zoi:@core/xorg/xtrans",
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
				},
			},
			dev = {
				required = {
					"zoi:@core/xorg/libx11",
					"zoi:@core/xorg/libxcb:dev",
					"zoi:@core/xorg/xorgproto",
				},
			},
		},
	},
})

local src = "libX11-" .. version

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-static", "--disable-xf86bigfont" })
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
		files.keep({ "usr/lib/libX11.so.*", "usr/lib/libX11-xcb.so.*", "usr/share/X11" })
	elseif sub == "dev" then
		files.remove({ "usr/lib/libX11.so.*", "usr/lib/libX11-xcb.so.*", "usr/share/X11" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			make -C "$SRC" check
			test -e "$ROOT/usr/lib/libX11.so.6"
			test -e "$ROOT/usr/lib/libX11-xcb.so.1"
			test -f "$ROOT/usr/share/X11/locale/locale.alias"
			test -f "$ROOT/usr/share/X11/XErrorDB"
		]],
		dev = [[
			test -f "$ROOT/usr/include/X11/Xlib.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" x11 x11-xcb
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src })
	end
	return true
end

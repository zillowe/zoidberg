local version = ZOI.VERSION or "1.2.3"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Arch Linux's sha512sums; the release is also checked against its
-- signature.
local sha512 =
	"069a1eb27a0ee1b29b251bb6c2d0688543a791d6862fad643279e86736e1c12ca6fc02b85b8611c225a9735dc00efab84672d42b547baa97304362f0c5ae0b5a"
-- Thomas E. Dickey, who signed this release (listed by Arch Linux).
local signing_keys = {
	"19882D92DDA4C400C22C0D56CC2AF4472167BE03",
}

-- As Arch Linux. Arch Linux makes default-cursors (the "default" theme,
-- which inherits Adwaita's cursors) required; here @main/default-cursors
-- is optional, as libXcursor works without it: X falls back to its core
-- cursors, and KDE Plasma sets its Breeze cursors itself.
-- Split as Rocky Linux splits X.Org libraries: main has the shared
-- libraries, dev the headers, .so links, pkg-config files, API manual pages
-- and specifications.

metadata({
	name = "libxcursor",
	repo = "core/xorg",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "X cursor management library",
	website = "https://gitlab.freedesktop.org/xorg/lib/libxcursor",
	git = "https://gitlab.freedesktop.org/xorg/lib/libxcursor",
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
		main = { "libXcursor.so" },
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
			libs = { "libXcursor.so.1" },
			hints = { dnf = "libXcursor", pacman = "libxcursor" },
		},
	},
	tags = { "c", "library", "x11", "xorg", "cursor" },
	sources = {
		{
			url = "https://xorg.freedesktop.org/releases/individual/lib/libXcursor-" .. version .. ".tar.xz",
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
					"zoi:@core/xorg/libxfixes:dev",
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
					"zoi:@core/glibc",
					"zoi:@core/xorg/libx11",
					"zoi:@core/xorg/libxfixes",
					"zoi:@core/xorg/libxrender",
				},
				optional = {
					"zoi:@main/default-cursors: the default cursor theme (Adwaita's cursors)",
				},
			},
			dev = {
				required = {
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxcursor",
					"zoi:@core/xorg/libxfixes:dev",
					"zoi:@core/xorg/libxrender:dev",
					"zoi:@core/xorg/xorgproto",
				},
			},
		},
	},
})

local src = "libXcursor-" .. version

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
		files.keep({ "usr/lib/libXcursor.so.*" })
	elseif sub == "dev" then
		files.remove({ "usr/lib/libXcursor.so.*" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			make -C "$SRC" check
			test -e "$ROOT/usr/lib/libXcursor.so.1"
			# Themes are searched in /usr/share/icons, where
			# @main/default-cursors installs the "default" theme.
			grep -aq '/usr/share/icons' "$ROOT/usr/lib/libXcursor.so.1"
		]],
		dev = [[
			test -f "$ROOT/usr/include/X11/Xcursor/Xcursor.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" xcursor
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src })
	end
	return true
end

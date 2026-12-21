local version = ZOI.VERSION or "1.0.2"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Arch Linux's sha512sums; the release is also checked against its
-- signature.
local sha512 =
	"7e12c386e5d1404db359f8004a141223b4c08a138a5589d087537ca667e9dd5cdc190f170a5fa991c1f8dd022896bb07bff540e262a0d30d542a3faea06d8c93"
-- Alan Coopersmith, who signs X.Org releases (listed by Arch Linux).
local signing_keys = {
	"3AB285232C46AE43D8E192F4DAB0F78EA6E7E2D2",
}

-- As Arch Linux (mpv's X11 output uses it for frame timing).
-- Split as Rocky Linux splits X.Org libraries: main has the shared
-- library, dev the headers, .so link, pkg-config file and API manual pages.

metadata({
	name = "libxpresent",
	repo = "main/xorg",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "X Present Extension library",
	website = "https://gitlab.freedesktop.org/xorg/lib/libxpresent",
	git = "https://gitlab.freedesktop.org/xorg/lib/libxpresent",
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
		main = { "libXpresent.so" },
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libXpresent.so.1" },
			hints = { dnf = "libXpresent", pacman = "libxpresent", apt = "libxpresent1" },
		},
		dev = {
			hints = { dnf = "libXpresent-devel", pacman = "libxpresent", apt = "libxpresent-dev" },
		},
	},
	tags = { "c", "library", "x11", "xorg", "extension", "present" },
	sources = {
		{
			url = "https://xorg.freedesktop.org/archive/individual/lib/libXpresent-" .. version .. ".tar.xz",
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
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxext:dev",
					"zoi:@core/xorg/libxfixes:dev",
					"zoi:@core/xorg/libxrandr:dev",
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
					"zoi:@core/xorg/libxfixes",
					"zoi:@core/xorg/libxrandr",
				},
			},
			dev = {
				required = {
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxfixes:dev",
					"zoi:@core/xorg/libxrandr:dev",
					"zoi:@main/xorg/libxpresent",
					"zoi:@core/xorg/xorgproto",
				},
			},
		},
	},
})

local src = "libXpresent-" .. version

function build()
	once.run("built", function()
		autotools.configure(src, { "--sysconfdir=/etc", "--disable-static" })
		-- As Arch Linux: link only the libraries it uses.
		sh.run([[sed -i -e 's/ -shared / -Wl,-O1,--as-needed\0/g' "$SRC/libtool"]], { SRC = src })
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
		files.keep({ "usr/lib/libXpresent.so.*" })
	elseif sub == "dev" then
		files.remove({ "usr/lib/libXpresent.so.*" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			make -C "$SRC" check
			test -e "$ROOT/usr/lib/libXpresent.so.1"
			readelf -d "$ROOT"/usr/lib/libXpresent.so.1 | grep -q libX11
		]],
		dev = [[
			test -f "$ROOT/usr/include/X11/extensions/Xpresent.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" xpresent
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src })
	end
	return true
end

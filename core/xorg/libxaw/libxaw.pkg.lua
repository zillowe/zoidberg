local version = ZOI.VERSION or "1.0.16"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Arch Linux's sha512sums; the release is also checked against its
-- signature.
local sha512 =
	"1cabad1a9b06dec7de601b977e844536823ee1a0045244acc42ca6b6107da9b4953736d94898a96cab40845eab77dae21e20e1fa66a3dfc4dedf575dfbca04aa"
-- Thomas E. Dickey, who signed this release (listed by Arch Linux).
local signing_keys = {
	"19882D92DDA4C400C22C0D56CC2AF4472167BE03",
}

-- As Arch Linux.
-- Split as Rocky Linux splits X.Org libraries: main has the shared
-- libraries, dev the headers, .so links, pkg-config files, API manual pages
-- and specifications.

metadata({
	name = "libxaw",
	repo = "core/xorg",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "X11 Athena Widget library",
	website = "https://gitlab.freedesktop.org/xorg/lib/libxaw",
	git = "https://gitlab.freedesktop.org/xorg/lib/libxaw",
	license = "MIT-open-group AND X11 AND HPND AND HPND-sell-variant AND SMLNJ AND NTP",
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
		main = { "libXaw6.so", "libXaw7.so" },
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
			libs = { "libXaw6.so.6", "libXaw7.so.7" },
			hints = { dnf = "libXaw", pacman = "libxaw" },
		},
	},
	tags = { "c", "library", "x11", "xorg", "toolkit", "widgets" },
	sources = {
		{
			url = "https://xorg.freedesktop.org/releases/individual/lib/libXaw-" .. version .. ".tar.xz",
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
					"zoi:@core/xorg/libxmu:dev",
					"zoi:@core/xorg/libxpm:dev",
					"zoi:@core/xorg/libxt:dev",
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
					"zoi:@core/xorg/libxmu",
					"zoi:@core/xorg/libxpm",
					"zoi:@core/xorg/libxt",
				},
			},
			dev = {
				required = {
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxaw",
					"zoi:@core/xorg/libxext:dev",
					"zoi:@core/xorg/libxmu:dev",
					"zoi:@core/xorg/libxpm:dev",
					"zoi:@core/xorg/libxt:dev",
					"zoi:@core/xorg/xorgproto",
				},
			},
		},
	},
})

local src = "libXaw-" .. version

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
		files.keep({ "usr/lib/libXaw*.so.*" })
	elseif sub == "dev" then
		files.remove({ "usr/lib/libXaw*.so.*" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			make -C "$SRC" check
			test -e "$ROOT/usr/lib/libXaw6.so.6"
			test -e "$ROOT/usr/lib/libXaw7.so.7"
		]],
		dev = [[
			test -f "$ROOT/usr/include/X11/Xaw/Box.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" xaw6 xaw7
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src })
	end
	return true
end

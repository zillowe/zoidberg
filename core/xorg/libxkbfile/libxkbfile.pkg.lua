local version = ZOI.VERSION or "1.2.0"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Arch Linux's sha512sums; the release is also checked against its
-- signature.
local sha512 =
	"772035b6bc1d692e8141e095fc2a8cf2ba7daed1d7148def862103160e0d7706f46865367befbbe4c777e7311b224d2cd4474f399d747b122dd395deac3e7cb7"
-- Alan Coopersmith, who signs X.Org releases (listed by Arch Linux).
local signing_keys = {
	"3AB285232C46AE43D8E192F4DAB0F78EA6E7E2D2",
}

-- As Arch Linux, with Meson.
-- Split as Rocky Linux splits X.Org libraries: main has the shared
-- libraries, dev the headers, .so links, pkg-config files, API manual pages
-- and specifications.

metadata({
	name = "libxkbfile",
	repo = "core/xorg",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "X11 keyboard file manipulation library",
	website = "https://gitlab.freedesktop.org/xorg/lib/libxkbfile",
	git = "https://gitlab.freedesktop.org/xorg/lib/libxkbfile",
	-- As Fedora (Arch Linux has LicenseRef-libxkbfile for the same notices).
	license = "MIT-open-group AND HPND AND SMLNJ",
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
		main = { "libxkbfile.so" },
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
			libs = { "libxkbfile.so.1" },
			hints = { dnf = "libxkbfile", pacman = "libxkbfile" },
		},
	},
	tags = { "c", "library", "x11", "xorg", "keyboard", "xkb" },
	sources = {
		{
			url = "https://xorg.freedesktop.org/releases/individual/lib/libxkbfile-" .. version .. ".tar.xz",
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
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/xorg/libx11:dev",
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
				},
			},
			dev = {
				required = {
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxkbfile",
					"zoi:@core/xorg/xorgproto",
				},
			},
		},
	},
})

local src = "libxkbfile-" .. version

function build()
	once.run("built", function()
		meson.setup(src, "build", {})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole, then each sub-package keeps its files.
	meson.install("build")
	if sub == "main" then
		files.keep({ "usr/lib/libxkbfile.so.*" })
	elseif sub == "dev" then
		files.remove({ "usr/lib/libxkbfile.so.*" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			meson test -C build --print-errorlogs
			test -e "$ROOT/usr/lib/libxkbfile.so.1"
		]],
		dev = [[
			test -f "$ROOT/usr/include/X11/extensions/XKBfile.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" xkbfile
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src })
	end
	return true
end

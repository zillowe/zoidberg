local version = ZOI.VERSION or "1.17.0"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Arch Linux's sha512sums; the release is also checked against its
-- signature.
local sha512 =
	"945b1f28e8b407a4d0ebf88c99ef3cbef763fd75e6eaa8e971946e44ce8dbe9b478c56ae85aaaadab7fdb25987e88570d9d4fb9ad2febd6d6bf21d644a0e10d0"
-- Matt Turner, who signed this release (listed by Arch Linux).
local signing_keys = {
	"3BB639E56F861FA2E86505690FDD682D974CA72A",
}

-- As Arch Linux, with the XInput and XKB extensions. The check library
-- (@core/check) runs upstream's unit tests.
-- Split as Rocky Linux splits X.Org libraries: main has the shared
-- libraries, dev the headers, .so links, pkg-config files, API manual pages
-- and specifications.

metadata({
	name = "libxcb",
	repo = "core/xorg",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "X11 client-side library (X protocol C-language Binding)",
	website = "https://gitlab.freedesktop.org/xorg/lib/libxcb",
	git = "https://gitlab.freedesktop.org/xorg/lib/libxcb",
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
		main = { "libxcb.so", "libxcb-xkb.so", "libxcb-xinput.so", "libxcb-randr.so", "libxcb-render.so", "libxcb-shm.so" },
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
			libs = { "libxcb.so.1", "libxcb-xkb.so.1", "libxcb-xinput.so.0", "libxcb-randr.so.0", "libxcb-render.so.0", "libxcb-shm.so.0" },
			hints = { dnf = "libxcb", pacman = "libxcb" },
		},
	},
	tags = { "c", "library", "x11", "xorg", "xcb" },
	sources = {
		{
			url = "https://xorg.freedesktop.org/releases/individual/lib/libxcb-" .. version .. ".tar.xz",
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
					"zoi:@core/check",
					"zoi:@core/gcc",
					"zoi:@core/libxslt",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/sed",
					"zoi:@core/xorg/libxau:dev",
					"zoi:@core/xorg/libxdmcp:dev",
					"zoi:@core/xorg/util-macros",
					"zoi:@core/xorg/xcb-proto",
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
					"zoi:@core/xorg/libxau",
					"zoi:@core/xorg/libxdmcp",
				},
			},
			dev = {
				required = {
					"zoi:@core/xorg/libxau:dev",
					"zoi:@core/xorg/libxcb",
					"zoi:@core/xorg/libxdmcp:dev",
				},
			},
		},
	},
})

local src = "libxcb-" .. version

function build()
	once.run("built", function()
		autotools.configure(src, { "--enable-xinput", "--enable-xkb", "--disable-static" })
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
		files.keep({ "usr/lib/libxcb*.so.*" })
	elseif sub == "dev" then
		files.remove({ "usr/lib/libxcb*.so.*" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			make -C "$SRC" -k check
			test -e "$ROOT/usr/lib/libxcb.so.1"
			test -e "$ROOT/usr/lib/libxcb-xkb.so.1"
			test -e "$ROOT/usr/lib/libxcb-xinput.so.0"
			test -e "$ROOT/usr/lib/libxcb-randr.so.0"
			test -e "$ROOT/usr/lib/libxcb-render.so.0"
			test -e "$ROOT/usr/lib/libxcb-shm.so.0"
		]],
		dev = [[
			test -f "$ROOT/usr/include/xcb/xcb.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" xcb xcb-xkb xcb-xinput xcb-randr xcb-render xcb-shm
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src })
	end
	return true
end

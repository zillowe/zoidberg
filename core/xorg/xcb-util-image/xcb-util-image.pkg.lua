local version = ZOI.VERSION or "0.4.1"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Arch Linux's sha512sums.
local sha512 =
	"9b47ba38b91196d76541b6ccabeaf291d3b91036f15422909cd6a79b3fd1a9786d5b1728e411bc41cfdf3d60a253485f4ef7c65ffa6ae646fa93439ec782746e"
-- Upstream signs the release with 4A193C06D35E7C670FA4EF0BA2FB9E081F2D130E
-- (Alan Coopersmith's earlier key, listed by Arch Linux), but it is a DSA-1024
-- key bound with SHA-1 self-signatures, which Zoi's verifier (Sequoia's
-- standard policy) rejects; the pinned hash is the trust anchor.

-- As Arch Linux.
-- Split as Rocky Linux splits X.Org libraries: main has the shared
-- libraries, dev the headers, .so links, pkg-config files, API manual pages
-- and specifications.

metadata({
	name = "xcb-util-image",
	repo = "core/xorg",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Utility library for XCB images (XImage and XShmImage)",
	website = "https://gitlab.freedesktop.org/xorg/lib/libxcb-image",
	git = "https://gitlab.freedesktop.org/xorg/lib/libxcb-image",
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
		main = { "libxcb-image.so" },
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
			libs = { "libxcb-image.so.0" },
			hints = { dnf = "xcb-util-image", pacman = "xcb-util-image" },
		},
	},
	tags = { "c", "library", "x11", "xorg", "xcb", "image" },
	sources = {
		{
			url = "https://xorg.freedesktop.org/releases/individual/lib/xcb-util-image-" .. version .. ".tar.xz",
			sha512 = sha512,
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
					"zoi:@core/xorg/libxcb:dev",
					"zoi:@core/xorg/util-macros",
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
				},
			},
			dev = {
				required = {
					"zoi:@core/xorg/libxcb:dev",
					"zoi:@core/xorg/xcb-util-image",
					"zoi:@core/xorg/xcb-util:dev",
				},
			},
		},
	},
})

local src = "xcb-util-image-" .. version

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
		files.keep({ "usr/lib/libxcb-image.so.*" })
	elseif sub == "dev" then
		files.remove({ "usr/lib/libxcb-image.so.*" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			make -C "$SRC" check
			test -e "$ROOT/usr/lib/libxcb-image.so.0"
		]],
		dev = [[
			test -f "$ROOT/usr/include/xcb/xcb_image.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" xcb-image
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src })
	end
	return true
end

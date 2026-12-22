local version = ZOI.VERSION or "1.0.13"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Arch Linux's sha512sums.
local sha512 =
	"80d7a11e6415fbe0fc50c3c2a1abf8f0f2ec38446c9c8d88ff48875cd94b8949cb1028f2ab37476c4b25cbd7eac34dde9132dd998c4e04ea576b95ae411ba946"
-- Upstream signs the release with 4A193C06D35E7C670FA4EF0BA2FB9E081F2D130E
-- (Alan Coopersmith's earlier key, listed by Arch Linux), but it is a DSA-1024
-- key bound with SHA-1 self-signatures, which Zoi's verifier (Sequoia's
-- standard policy) rejects; the pinned hash is the trust anchor.

-- As Arch Linux.
-- Split as Rocky Linux splits X.Org libraries: main has the shared
-- libraries, dev the headers, .so links, pkg-config files, API manual pages
-- and specifications.

metadata({
	name = "libxv",
	repo = "core/xorg",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "X11 Video extension library",
	website = "https://gitlab.freedesktop.org/xorg/lib/libxv",
	git = "https://gitlab.freedesktop.org/xorg/lib/libxv",
	license = "SMLNJ AND HPND-sell-variant",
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
		main = { "libXv.so" },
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
			libs = { "libXv.so.1" },
			hints = { dnf = "libXv", pacman = "libxv" },
		},
	},
	tags = { "c", "library", "x11", "xorg", "extension", "video" },
	sources = {
		{
			url = "https://xorg.freedesktop.org/releases/individual/lib/libXv-" .. version .. ".tar.xz",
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
					"zoi:@core/xorg/libxv",
					"zoi:@core/xorg/xorgproto",
				},
			},
		},
	},
})

local src = "libXv-" .. version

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
		files.keep({ "usr/lib/libXv.so.*" })
	elseif sub == "dev" then
		files.remove({ "usr/lib/libXv.so.*" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			make -C "$SRC" check
			test -e "$ROOT/usr/lib/libXv.so.1"
		]],
		dev = [[
			test -f "$ROOT/usr/include/X11/extensions/Xvlib.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" xv
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src })
	end
	return true
end

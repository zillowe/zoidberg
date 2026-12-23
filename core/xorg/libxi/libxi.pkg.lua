local version = ZOI.VERSION or "1.8.4"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Alpine Linux's sha512sums (Arch Linux builds the signed git tag
-- instead); the release is also checked against its signature, made with
-- the key Arch Linux lists for the tag.
local sha512 =
	"7cfff5989b4fa375372ac5e28e6c6a9249ff14c1dc6e0c4feeafa7f356e157882c5df30c17b757aabe47a34b8a6da7ab796be5809fe82b6f25bd45cceb1991d1"
-- Alan Coopersmith, who signs X.Org releases (listed by Arch Linux).
local signing_keys = {
	"3AB285232C46AE43D8E192F4DAB0F78EA6E7E2D2",
}

-- As Arch Linux, from the release tarball instead of the git tag (which
-- ships the manual pages prebuilt, so asciidoc and xmlto are not needed).
-- Split as Rocky Linux splits X.Org libraries: main has the shared
-- libraries, dev the headers, .so links, pkg-config files, API manual pages
-- and specifications.

metadata({
	name = "libxi",
	repo = "core/xorg",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "X11 Input extension library",
	website = "https://gitlab.freedesktop.org/xorg/lib/libxi",
	git = "https://gitlab.freedesktop.org/xorg/lib/libxi",
	license = "MIT-open-group AND SMLNJ AND MIT",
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
		main = { "libXi.so" },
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
			libs = { "libXi.so.6" },
			hints = { dnf = "libXi", pacman = "libxi" },
		},
	},
	tags = { "c", "library", "x11", "xorg", "extension", "input" },
	sources = {
		{
			url = "https://xorg.freedesktop.org/releases/individual/lib/libXi-" .. version .. ".tar.xz",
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
					"zoi:@core/xorg/libxfixes:dev",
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
				},
			},
			dev = {
				required = {
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxext:dev",
					"zoi:@core/xorg/libxfixes:dev",
					"zoi:@core/xorg/libxi",
					"zoi:@core/xorg/xorgproto",
				},
			},
		},
	},
})

local src = "libXi-" .. version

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
		files.keep({ "usr/lib/libXi.so.*" })
	elseif sub == "dev" then
		files.remove({ "usr/lib/libXi.so.*" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			make -C "$SRC" check
			test -e "$ROOT/usr/lib/libXi.so.6"
		]],
		dev = [[
			test -f "$ROOT/usr/include/X11/extensions/XInput2.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" xi
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src })
	end
	return true
end

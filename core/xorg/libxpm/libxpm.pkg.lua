local version = ZOI.VERSION or "3.5.20"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Alpine Linux's sha512sums (Arch Linux builds the signed git tag
-- instead); the release is also checked against its signature, made with
-- the key Arch Linux lists for the tag.
local sha512 =
	"389f1f3a228d9953587f707b6be455dceebc28e7ff181f01fc9089ea2b6fe67d09f0aaef7d18eaf292bab1c7a7baf10f25928006a272c5d8f3b021d0a82f4225"
-- Alan Coopersmith, who signs X.Org releases (listed by Arch Linux).
local signing_keys = {
	"3AB285232C46AE43D8E192F4DAB0F78EA6E7E2D2",
}

-- As Arch Linux (compressed files are not opened through gzip and
-- compress), from the release tarball instead of the git tag. main also has
-- the cxpm and sxpm tools.
-- Split as Rocky Linux splits X.Org libraries: main has the shared
-- libraries, dev the headers, .so links, pkg-config files, API manual pages
-- and specifications.

metadata({
	name = "libxpm",
	repo = "core/xorg",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "X11 pixmap library",
	website = "https://gitlab.freedesktop.org/xorg/lib/libxpm",
	git = "https://gitlab.freedesktop.org/xorg/lib/libxpm",
	license = "MIT AND X11-distribute-modifications-variant",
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
		main = { "cxpm", "sxpm" },
		dev = {},
	},
	sub_provides = {
		main = { "libXpm.so" },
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
			libs = { "libXpm.so.4" },
			hints = { dnf = "libXpm", pacman = "libxpm" },
		},
	},
	tags = { "c", "library", "x11", "xorg", "image", "xpm" },
	sources = {
		{
			url = "https://xorg.freedesktop.org/releases/individual/lib/libXpm-" .. version .. ".tar.xz",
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
					"zoi:@core/xorg/libxt",
				},
			},
			dev = {
				required = {
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxpm",
					"zoi:@core/xorg/xorgproto",
				},
			},
		},
	},
})

local src = "libXpm-" .. version

function build()
	once.run("built", function()
		autotools.configure(src, { "--sysconfdir=/etc", "--disable-static", "--disable-open-zfile" })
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
		files.keep({ "usr/lib/libXpm.so.*", "usr/bin", "usr/share/man/man1" })
	elseif sub == "dev" then
		files.remove({ "usr/lib/libXpm.so.*", "usr/bin", "usr/share/man/man1" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			make -C "$SRC" check
			test -e "$ROOT/usr/lib/libXpm.so.4"
			test -x "$ROOT/usr/bin/cxpm"
			test -x "$ROOT/usr/bin/sxpm"
		]],
		dev = [[
			test -f "$ROOT/usr/include/X11/xpm.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" xpm
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src })
	end
	return true
end

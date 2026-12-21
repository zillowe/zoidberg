local version = ZOI.VERSION or "0.3"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The Yocto Project's cgit snapshot of the 0.3 tag; the hash matches Arch
-- Linux's PKGBUILD (sha256). Upstream signs nothing.
local sha256 = "d282fa6481a5b85f71e36e8bad4cfa938cc8eaac4c42ffa27f9203ac634813f4"

-- A small library that sends fake key events to X11 through XTEST
-- (on-screen keyboards and input tools under Xwayland), as Arch Linux
-- builds it: the build system is generated (autogen.sh) and the library
-- links libX11 explicitly, as Arch Linux's make line does. The release has
-- no license file; the notice from src/libfakekey.c is installed. Upstream has
-- no tests; test() builds a program against the staged library. Split
-- into main (the library) and dev (header, .so link and pkg-config file).

metadata({
	name = "libfakekey",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "X virtual keyboard library",
	website = "https://git.yoctoproject.org/libfakekey/",
	git = "https://git.yoctoproject.org/libfakekey",
	-- The sources say LGPL-2.0-or-later (Arch Linux lists "GPL").
	license = "LGPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Matthew Allum and the Yocto Project",
		website = "https://git.yoctoproject.org/libfakekey/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libfakekey.so" },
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
			libs = { "libfakekey.so.0" },
			hints = { dnf = "libfakekey", pacman = "libfakekey", apt = "libfakekey0" },
		},
	},
	tags = { "c", "library", "x11", "input" },
	sources = {
		{
			url = "https://git.yoctoproject.org/cgit/cgit.cgi/libfakekey/snapshot/libfakekey-" .. version .. ".tar.gz",
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/gcc",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxtst:dev",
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
					"zoi:@core/xorg/libxtst",
				},
			},
			dev = {
				required = {
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxtst:dev",
					"zoi:@main/libfakekey",
				},
			},
		},
	},
})

local src = "libfakekey-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libfakekey.so",
	"usr/lib/pkgconfig",
}

function build()
	once.run("built", function()
		sh.run([[cd "$SRC" && NOCONFIGURE=1 ./autogen.sh]], { SRC = src })
		autotools.configure(src, { "--sysconfdir=/etc", "--localstatedir=/var", "--disable-static" })
		autotools.as_needed(src)
		autotools.make(src, { "AM_LDFLAGS=-lX11" })
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	files.remove({ "usr/lib/*.la" })
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	sh.run([[sed -n '/Copyright/,/USA/p' "$SRC/src/libfakekey.c" | sed 's/^ \* \{0,1\}//' > LICENSE.libfakekey]], { SRC = src })
	zlicense("LICENSE.libfakekey")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			readelf -d "$ROOT/usr/lib/libfakekey.so.0" | grep -q 'libXtst'
			readelf -d "$ROOT/usr/lib/libfakekey.so.0" | grep -q 'libX11'
			nm -D --defined-only "$ROOT/usr/lib/libfakekey.so.0" | grep -q ' fakekey_press_keysym$'
		]],
		dev = [[
			test -f "$ROOT/usr/include/fakekey/fakekey.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" libfakekey
		]],
	}
	sh.run(checks[sub])
	return true
end

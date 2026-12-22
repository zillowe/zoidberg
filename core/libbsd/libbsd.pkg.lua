local version = ZOI.VERSION or "0.12.2"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The hash matches Alpine Linux's APKBUILD (sha512) for freedesktop.org's
-- release tarball (Arch Linux builds Guillem Jover's signed git tag).
local sha512 =
	"ce43e4f0486d5f00d4a8119ee863eaaa2f968cae4aa3d622976bb31ad601dfc565afacef7ebade5eba33fff1c329b5296c6387c008d1e1805d878431038f8b21"

-- As Arch Linux builds it (on libmd, with upstream's tests); the static
-- libbsd.a and the explicit_bzero(3) page (man-pages has it) are dropped,
-- libbsd-ctor.a (linked by programs using setproctitle) is kept in dev.
-- core/sndio links it.

metadata({
	name = "libbsd",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Utility functions from BSD systems (strlcpy, arc4random, ...)",
	website = "https://libbsd.freedesktop.org/",
	git = "https://gitlab.freedesktop.org/libbsd/libbsd",
	license = "BSD-3-Clause AND ISC AND MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Guillem Jover and the libbsd contributors",
		website = "https://libbsd.freedesktop.org/",
	},
	-- main: libbsd.so.0
	-- dev: the headers, libbsd.so, libbsd-ctor.a, pkg-config files and
	-- manual pages
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libbsd.so" },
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
			libs = { "libbsd.so.0" },
			hints = { dnf = "libbsd", pacman = "libbsd", apt = "libbsd0" },
		},
	},
	tags = { "c", "library", "bsd", "compat" },
	sources = {
		{
			url = "https://libbsd.freedesktop.org/releases/libbsd-" .. version .. ".tar.xz",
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
					"zoi:@core/libmd",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/libmd",
				},
			},
			dev = {
				required = {
					"zoi:@core/libbsd",
					"zoi:@core/libmd",
				},
			},
		},
	},
})

local src = "libbsd-" .. version

function build()
	once.run("built", function()
		autotools.configure(src, {})
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole, then each sub-package keeps its files; no libtool
	-- archives.
	autotools.install(src)
	files.remove({ "usr/lib/*.la", "usr/lib/libbsd.a", "usr/share/man/man3/explicit_bzero.3*" })
	if sub == "main" then
		files.keep({ "usr/lib/libbsd.so.*" })
	elseif sub == "dev" then
		files.remove({ "usr/lib/libbsd.so.*" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			make -C "$SRC" check
			readelf -d "$ROOT/usr/lib/libbsd.so.0" | grep -q 'libmd'
		]],
		dev = [[
			test -f "$ROOT/usr/include/bsd/string.h"
			test -f "$ROOT/usr/lib/libbsd-ctor.a"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libbsd)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end

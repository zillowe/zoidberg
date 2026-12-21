local version = ZOI.VERSION or "2.6.6"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (with its configure script); the hash matches
-- Alpine Linux's APKBUILD and Gentoo's Manifest (sha512). Arch Linux builds
-- the git tag signed by Hubert Figuière, which needs a checkout.
local sha512 =
	"68d882c1e8a3bd0e40afc2120ebe646d6308d599cc30abfec0218f603e9f85c11f1b01e7ba97a665bad435502e632d4ad6a7f082e6bc067e1362b9036993edd8"

-- Exempi, a C library for XMP metadata built on Adobe's XMP SDK, as
-- Arch Linux builds exempi: libexempi (expat, zlib) and the exempi tool,
-- without upstream's Boost unit tests (--disable-unittest, as Arch Linux).
-- Papers reads document metadata with it.
-- Split into main (the library and tool) and dev (headers, .so link and
-- pkg-config file).

local sources = {
	{
		url = "https://libopenraw.freedesktop.org/download/exempi-" .. version .. ".tar.xz",
		sha512 = sha512,
	},
}

metadata({
	name = "exempi",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library to parse XMP metadata",
	website = "https://libopenraw.freedesktop.org/exempi/",
	git = "https://gitlab.freedesktop.org/libopenraw/exempi",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Hubert Figuière and the Exempi contributors",
		website = "https://gitlab.freedesktop.org/libopenraw/exempi",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "exempi" },
		dev = {},
	},
	sub_provides = {
		main = { "libexempi.so" },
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
			libs = { "libexempi.so.8" },
			hints = { dnf = "exempi", pacman = "exempi", apt = "libexempi8" },
		},
	},
	tags = { "c++", "library", "xmp", "metadata" },
	sources = sources,
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/expat",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/expat",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/zlib",
				},
			},
			dev = {
				required = {
					"zoi:@main/exempi",
				},
			},
		},
	},
})

local src = "exempi-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libexempi.so",
	"usr/lib/pkgconfig",
}

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--sysconfdir=/etc",
			"--localstatedir=/var",
			"--disable-static",
			"--disable-unittest",
		})
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[rm -f "$ROOT"/usr/lib/*.la]])
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's checks (make check, as Arch Linux's check()), then the
		-- staged library and tool.
		main = [[
			make -C "$SRC" check
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			test -e "$ROOT/usr/lib/libexempi.so.8"
			readelf -d "$ROOT/usr/lib/libexempi.so.8" | grep -q 'libexpat'
			test -x "$ROOT/usr/bin/exempi"
		]],
		dev = [[
			test -f "$ROOT/usr/include/exempi-2.0/exempi/xmp.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion exempi-2.0)" = "$VER"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end

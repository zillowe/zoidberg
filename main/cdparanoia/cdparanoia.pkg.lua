local version = ZOI.VERSION or "10.2"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Arch Linux's sha512sums (and Gentoo's Manifest). Upstream
-- publishes no signature.
local sha512 =
	"4ab0a0f5ef44d56c1af72d1fc1035566a1a89c4eeddb9e8baea675fe51c06138d913342afc8bed167d9fa55672fa25a2763ce21f7e24c1232e4739aff20733a7"

-- As Arch Linux builds it, with Arch's patches (patches/): upstream's SVN
-- r15338 (SG_IO and device handling fixes), and Fedora's format-security,
-- LDFLAGS and GNU config files fixes; configure is regenerated, the build
-- is serial (upstream's Makefiles are not parallel-safe) and no static
-- libraries are kept. main has cdparanoia, its manual page and the
-- libcdda_interface and libcdda_paranoia libraries; dev the headers and .so
-- links.

metadata({
	name = "cdparanoia",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Compact Disc Digital Audio extraction tool and libraries",
	website = "https://www.xiph.org/paranoia/",
	git = "https://gitlab.xiph.org/xiph/cdparanoia",
	-- As Arch Linux: the program GPL, the libraries LGPL.
	license = "GPL-2.0-or-later AND LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Monty and the Xiph.Org Foundation",
		website = "https://www.xiph.org/",
	},
	-- main: cdparanoia, libcdda_interface.so.0 and libcdda_paranoia.so.0
	-- dev: the headers and .so links
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "cdparanoia" },
		dev = {},
	},
	sub_provides = {
		main = { "libcdda_interface.so", "libcdda_paranoia.so" },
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
			libs = { "libcdda_interface.so.0", "libcdda_paranoia.so.0" },
			commands = { "cdparanoia" },
			hints = { dnf = "cdparanoia", pacman = "cdparanoia", apt = "cdparanoia" },
		},
	},
	tags = {
		"c",
		"cli",
		"library",
		"audio",
		"cd",
	},
	sources = {
		{
			url = "https://downloads.xiph.org/releases/cdparanoia/cdparanoia-III-" .. version .. ".src.tgz",
			sha512 = sha512,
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
					"zoi:@core/make",
					"zoi:@core/patch",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@main/cdparanoia",
				},
			},
		},
	},
})

local src = "cdparanoia-III-" .. version
local dev_files = { "usr/include", "usr/lib/libcdda_interface.so", "usr/lib/libcdda_paranoia.so" }

function prepare()
	once.run("prepared", function()
		-- Arch Linux's order and strip levels.
		sh.run([[
			cd "$SRC"
			patch -p0 -i "$PKGLUADIR/patches/cdparanoia-r15388.patch"
			patch -p1 -i "$PKGLUADIR/patches/cdparanoia-10.2-format-security.patch"
			patch -p1 -i "$PKGLUADIR/patches/cdparanoia-10.2-ldflags.patch"
			patch -p1 -i "$PKGLUADIR/patches/cdparanoia-use-proper-gnu-config-files.patch"
			autoreconf -fiv
		]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		sh.run([[
			cd "$SRC"
			./configure --prefix=/usr --mandir=/usr/share/man
			make -j1
		]], { SRC = src })
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Upstream's Makefile has no DESTDIR: the prefixes point into the
	-- staged root, as Arch Linux installs it.
	sh.run([[make -C "$SRC" -j1 prefix="$ROOT/usr" MANDIR="$ROOT/usr/share/man" install]], { SRC = src })
	files.remove({ "usr/lib/*.a" })
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING-GPL")
	zlicense(src .. "/COPYING-LGPL")
end

function test(args)
	local sub = (args and args.sub) or "main"
	-- No upstream tests (they need an audio CD): the staged program and
	-- libraries.
	local checks = {
		main = [[
			test -e "$ROOT/usr/lib/libcdda_interface.so.0"
			test -e "$ROOT/usr/lib/libcdda_paranoia.so.0"
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/cdparanoia" --version 2>&1 | grep -q "$VER"
		]],
		dev = [[
			test -f "$ROOT/usr/include/cdda_interface.h"
			test -f "$ROOT/usr/include/cdda_paranoia.h"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end

local version = ZOI.VERSION or "1.16"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The release tarball; the hash matches Fedora's sources file (sha512) and
-- Arch Linux's PKGBUILD (sha256). Upstream signs nothing. patches/ holds
-- Arch Linux's (from ALT Linux) fix of the i386 asm check under LTO, whose
-- sha256 matches the PKGBUILD too.
local sha512 =
	"10d85ed3fada80951223c65e923b5e6ee3e76e071575971d5b09b996b477ec5ff2403e0337c44963c6b441cc3ba6c4f7009541124a25c16b7721fdebd1f774b9"

-- Potrace, which traces bitmaps into smooth vector outlines (PBM/PGM/PPM/
-- BMP into SVG, PDF, EPS, DXF, ...), as Arch Linux builds it: the potrace
-- and mkbitmap programs and the shared libpotrace (Arch's
-- --with-libpotrace), which Inkscape's Trace Bitmap uses. Upstream's
-- tests (make check) run in test().
-- Split into main (the programs, library and manual pages) and dev (the
-- header and .so link; Arch keeps them in the one package).

metadata({
	name = "potrace",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Utility for tracing a bitmap into a smooth, scalable image",
	website = "https://potrace.sourceforge.net/",
	git = "https://potrace.sourceforge.net/",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Peter Selinger",
		website = "https://potrace.sourceforge.net/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "mkbitmap", "potrace" },
		dev = {},
	},
	sub_provides = {
		main = { "libpotrace.so" },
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
			libs = { "libpotrace.so.0" },
			hints = { dnf = "potrace", pacman = "potrace", apt = "potrace" },
		},
	},
	tags = { "graphics", "vector", "tracing", "cli", "library" },
	sources = {
		{
			url = {
				"https://potrace.sourceforge.net/download/" .. version .. "/potrace-" .. version .. ".tar.gz",
				"https://downloads.sourceforge.net/potrace/potrace-" .. version .. ".tar.gz",
			},
			sha512 = sha512,
		},
		{ path = "patches/potrace-1.16-lto.patch" },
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
					"zoi:@core/patch",
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/zlib",
				},
			},
			dev = {
				required = {
					"zoi:@main/potrace",
				},
			},
		},
	},
})

local src = "potrace-" .. version
local dev_files = { "usr/include", "usr/lib/libpotrace.so" }

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/potrace-1.16-lto.patch"
			cd "$SRC" && autoreconf -fiv
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, { "--mandir=/usr/share/man", "--with-libpotrace", "--disable-static" })
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[rm -f "$ROOT"/usr/lib/libpotrace.la]])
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
		-- Upstream's tests, then the staged potrace traces a bitmap of a
		-- filled square into SVG.
		main = [[
			make -C "$SRC" check
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			"$ROOT/usr/bin/potrace" --version | grep -q "potrace $VER"
			printf 'P1\n8 8\n0 0 0 0 0 0 0 0\n0 1 1 1 1 1 1 0\n0 1 1 1 1 1 1 0\n0 1 1 1 1 1 1 0\n0 1 1 1 1 1 1 0\n0 1 1 1 1 1 1 0\n0 1 1 1 1 1 1 0\n0 0 0 0 0 0 0 0\n' > square.pbm
			"$ROOT/usr/bin/potrace" -s -o square.svg square.pbm
			grep -q '<path' square.svg
			"$ROOT/usr/bin/mkbitmap" --version >/dev/null
			test -e "$ROOT/usr/lib/libpotrace.so.0"
		]],
		dev = [[
			test -f "$ROOT/usr/include/potracelib.h"
			test -L "$ROOT/usr/lib/libpotrace.so"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end

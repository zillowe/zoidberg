local version = ZOI.VERSION or "0.99.beta20"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Fedora's sources file and
-- Gentoo's Manifest (SHA512). Arch Linux builds the git tag. Upstream signs
-- nothing.
local sha512 =
	"8cfb84351f9022c62b655822a9558fbe187260fc18ad89ccf99863c499759fba497388066d066fa529f29d6f808be02a6948849ee19617617ade59b3f5c410eb"

-- libcaca, the colour ASCII art library, as Arch Linux builds it: with
-- Arch's two patches (patches/: a divide-by-zero fix, CVE-2022-0856, and
-- LTO kept out of configure's FPU checks), autoreconf, the S-Lang,
-- ncurses, X11 and OpenGL (freeglut) drivers, the C++ binding and the
-- Python bindings, with upstream's tests. Differences: Imlib2 is not
-- packaged, so cacaview and img2txt load images with libcaca's own loader
-- (BMP and other simple formats) instead; the Doxygen manual is not built
-- (it needs LaTeX). gst-plugins-good's cacasink uses it.
--   main:   libcaca.so.0, libcaca++.so.0, the programs and caca.txt
--   dev:    the headers, .so links, pkg-config files and caca-config
--   python: the caca Python module (ctypes)

metadata({
	name = "libcaca",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Color ASCII art library",
	website = "http://caca.zoy.org/wiki/libcaca",
	git = "https://github.com/cacalabs/libcaca",
	license = "WTFPL",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Sam Hocevar",
		website = "http://caca.zoy.org/",
	},
	sub_packages = { "main", "dev", "python" },
	main_subs = { "main" },
	sub_bins = {
		main = { "cacaclock", "cacademo", "cacafire", "cacaplay", "cacaserver", "cacaview", "img2txt" },
		dev = { "caca-config" },
		python = {},
	},
	sub_provides = {
		main = { "libcaca.so", "libcaca++.so" },
		dev = {},
		python = {},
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
			libs = { "libcaca.so.0" },
			hints = { dnf = "libcaca", pacman = "libcaca", apt = "libcaca0" },
		},
	},
	tags = { "c", "library", "graphics", "ascii-art" },
	sources = {
		{
			url = "https://github.com/cacalabs/libcaca/releases/download/v"
				.. version
				.. "/libcaca-"
				.. version
				.. ".tar.bz2",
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
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/ncurses",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/slang",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/zlib",
					"zoi:@main/freeglut",
					"zoi:@main/glu",
					"zoi:@main/libglvnd",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/ncurses",
					"zoi:@core/slang",
					"zoi:@core/xorg/libx11",
					"zoi:@core/zlib",
					"zoi:@main/freeglut",
					"zoi:@main/glu",
					"zoi:@main/libglvnd",
				},
				optional = {
					"zoi:@main/libcaca:python:for the Python bindings",
				},
			},
			dev = {
				required = {
					"zoi:@main/libcaca",
				},
			},
			python = {
				required = {
					"zoi:@core/python",
					"zoi:@main/libcaca",
				},
			},
		},
	},
})

local src = "libcaca-" .. version
local dev_files = {
	"usr/bin/caca-config",
	"usr/include",
	"usr/lib/libcaca.so",
	"usr/lib/libcaca++.so",
	"usr/lib/pkgconfig",
}
local python_files = { "usr/lib/python*" }

function prepare()
	once.run("prepared", function()
		sh.run([[
			patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/libcaca-0.99.beta20-CVE-2022-0856.patch"
			patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/libcaca-0.99.beta20-config-lto.patch"
			patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/libcaca-0.99.beta20-common-image-alloc.patch"
			cd "$SRC" && autoreconf -fiv
		]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--sysconfdir=/etc",
			"--localstatedir=/var",
			"--disable-static",
			"--enable-slang",
			"--enable-ncurses",
			"--enable-x11",
			"--enable-gl",
			"--enable-cxx",
			"--enable-python",
			"--disable-ruby",
			"--disable-java",
			"--disable-csharp",
			"--disable-imlib2",
			"--disable-doc",
		})
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[find "$ROOT/usr/lib" -name '*.la' -delete; rm -rf "$ROOT/usr/share/doc"]])
	if sub == "main" then
		files.remove(dev_files)
		files.remove(python_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "python" then
		files.keep(python_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (as Arch Linux's check()), then the staged
		-- library links its drivers and img2txt renders a generated BMP.
		main = [[
			make -C "$SRC" check
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			lib="$ROOT/usr/lib/libcaca.so.0"
			for n in libX11 libGL libglut libncurses libslang; do
				readelf -d "$lib" | grep -q "NEEDED.*$n"
			done
			test -e "$ROOT/usr/lib/libcaca++.so.0"
			python3 - <<'EOF2'
import struct
w = h = 16
row = b"".join(bytes((x * 16, 255 - x * 16, 128)) for x in range(w))
pix = row * h
hdr = b"BM" + struct.pack("<IHHI", 54 + len(pix), 0, 0, 54)
dib = struct.pack("<IiiHHIIiiII", 40, w, h, 1, 24, 0, len(pix), 2835, 2835, 0, 0)
open("t.bmp", "wb").write(hdr + dib + pix)
EOF2
			"$ROOT/usr/bin/img2txt" -W 20 -f utf8 t.bmp | grep -q .
			rm t.bmp
		]],
		dev = [[
			test -f "$ROOT/usr/include/caca.h"
			test -f "$ROOT/usr/include/caca++.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" caca
		]],
		python = [[
			site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
			test -f "$site/caca/__init__.py"
			LD_LIBRARY_PATH="$SRC/caca/.libs" PYTHONPATH="$site" python3 -c 'import caca.canvas'
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src })
	end
	return true
end

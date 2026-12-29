local version = ZOI.VERSION or "1.28.7"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's source tarball (with its third-party submodules); the hash
-- matches Alpine Linux's APKBUILD (SHA512). Arch Linux builds the git tag
-- and its submodules. Upstream signs nothing.
local sha512 =
	"525f1fb4e1a6f0e3c333fadfa4dc96ea68fd4b4fe69d667cda2247146bdbd9a3a2b0b4e550c7f773a5901523d52044b6da4bd6e0b9597e92bf87b9823d0407c0"

-- MuPDF, as Arch Linux builds it: a shared libmupdf with the system
-- Brotli, curl, FreeType, freeglut, Gumbo, HarfBuzz, jbig2dec, libjpeg,
-- OpenJPEG, zlib, Tesseract and Leptonica (OCR), without barcodes
-- (upstream's default, barcode=no), and upstream's bundled MuJS, lcms2 fork (lcms2mt) and
-- extract, as Arch Linux keeps them; Arch's pkg-config file, desktop file
-- and icon (files/); built single-job as Arch Linux does. Differences:
-- cmark-gfm is not packaged, so the bundled copy is used (Arch Linux
-- patches in the system one); the C++ and Python bindings (Arch's
-- libmupdfcpp and python-mupdf) are not built: they are generated with
-- libclang's Python bindings, not packaged. cups-filters renders PDF with
-- mutool.
--   main:   libmupdf.so.28 [libmupdf]
--   dev:    the headers, .so link and pkg-config file
--   tools:  mutool, muraster and mupdf-x11-curl [mupdf-tools]
--   viewer: the X11 viewer, mupdf [mupdf]
--   gl:     the OpenGL viewer, as mupdf-gl (Arch's mupdf-gl installs it
--           as mupdf, conflicting with the X11 one)

metadata({
	name = "mupdf",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Lightweight PDF, XPS and E-book viewer and toolkit",
	title = "MuPDF",
	long_description = [[
MuPDF opens PDF, XPS and EPUB files and comics quickly, in a window that shows nothing but the page. It is used with the keyboard and the mouse.

- Searches, follows links and shows the table of contents
- Has two viewers: `mupdf-gl`, which can also add notes to a PDF, and the simpler `mupdf`
- Converts, repairs and inspects such files with `mutool`
]],
	categories = { "office" },
	website = "https://mupdf.com/",
	git = "https://github.com/ArtifexSoftware/mupdf",
	license = "AGPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Artifex Software",
		website = "https://artifex.com/",
	},
	sub_packages = { "main", "dev", "tools", "viewer", "gl" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		tools = { "mutool", "muraster", "mupdf-x11-curl" },
		viewer = { "mupdf" },
		gl = { "mupdf-gl" },
	},
	sub_provides = {
		main = { "libmupdf.so" },
		dev = {},
		tools = {},
		viewer = {},
		gl = {},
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
			libs = { "libmupdf.so.28" },
			hints = { pacman = "libmupdf" },
		},
		tools = {
			commands = { "mutool" },
			hints = { dnf = "mupdf", pacman = "mupdf-tools", apt = "mupdf-tools" },
		},
	},
	tags = { "c", "library", "pdf", "viewer", "document" },
	ci = {
		-- A large C and C++ build, run single-job as Arch Linux does.
		tags = {
			["linux-amd64"] = "saas-linux-2xlarge-amd64",
			linux = "saas-linux-2xlarge-amd64",
		},
		timeout = "5h",
	},
	sources = {
		{
			url = "https://mupdf.com/downloads/archive/mupdf-" .. version .. "-source.tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/brotli:dev",
					"zoi:@core/curl",
					"zoi:@core/freetype2",
					"zoi:@core/gcc",
					"zoi:@core/harfbuzz",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/make",
					"zoi:@core/openjpeg2:dev",
					"zoi:@core/openssl",
					"zoi:@core/pkgconf",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxext:dev",
					"zoi:@core/xorg/libxrandr:dev",
					"zoi:@core/zlib",
					"zoi:@main/desktop-file-utils",
					"zoi:@main/freeglut",
					"zoi:@main/glu",
					"zoi:@main/gumbo-parser:dev",
					"zoi:@main/jbig2dec:dev",
					"zoi:@main/leptonica:dev",
					"zoi:@main/libglvnd",
					"zoi:@main/tesseract:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/brotli:libs",
					"zoi:@core/freetype2",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/harfbuzz",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/openjpeg2",
					"zoi:@core/zlib",
					"zoi:@main/gumbo-parser",
					"zoi:@main/jbig2dec",
					"zoi:@main/leptonica",
					"zoi:@main/tesseract",
				},
			},
			dev = {
				required = {
					"zoi:@core/freetype2",
					"zoi:@main/mupdf",
				},
			},
			tools = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/glibc",
					"zoi:@core/openssl",
					"zoi:@core/xorg/libx11",
					"zoi:@core/xorg/libxext",
					"zoi:@main/mupdf",
				},
			},
			viewer = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/xorg/libx11",
					"zoi:@core/xorg/libxext",
					"zoi:@main/desktop-file-utils",
					"zoi:@main/mupdf",
				},
			},
			gl = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/openssl",
					"zoi:@main/desktop-file-utils",
					"zoi:@main/freeglut",
					"zoi:@main/libglvnd",
					"zoi:@main/mupdf",
				},
			},
		},
	},
})

local src = "mupdf-" .. version .. "-source"
local make_args = [[shared=yes build=release prefix=/usr VENV_FLAG=]]
-- Arch Linux's user.make, with the bundled cmark-gfm. HAVE_GLUT: otherwise
-- the Makefile leaves mupdf-gl out silently when gl.pc, x11.pc or xrandr.pc
-- is missing.
local user_make = [[
LINUX_OR_OPENBSD := yes
HAVE_GLUT := yes
USE_SYSTEM_CMARK_GFM := no
USE_SYSTEM_CURL := yes
USE_SYSTEM_FREETYPE := yes
USE_SYSTEM_GLUT := yes
USE_SYSTEM_GUMBO := yes
USE_SYSTEM_HARFBUZZ := yes
USE_SYSTEM_JBIG2DEC := yes
USE_SYSTEM_JPEGXR := yes
USE_SYSTEM_LCMS2 := no
USE_SYSTEM_LEPTONICA := yes
USE_SYSTEM_LIBJPEG := yes
USE_SYSTEM_LIBS := yes
USE_SYSTEM_MUJS := no
USE_SYSTEM_OPENJPEG := yes
USE_SYSTEM_TESSERACT := yes
USE_SYSTEM_ZLIB := yes
USE_TESSERACT := yes
]]

function prepare()
	once.run("prepared", function()
		sh.run([[printf '%s' "$USER_MAKE" > "$SRC/user.make"]], { SRC = src, USER_MAKE = user_make })
	end)
end

function build()
	once.run("built", function()
		sh.run([[make -C "$SRC" -j1 ]] .. make_args .. [[ libs apps extra-apps]], { SRC = src })
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"
	local out = src .. "/build/shared-release"

	if sub == "main" or sub == "dev" then
		sh.run(
			[[make -C "$SRC" ]] .. make_args .. [[ DESTDIR="$ROOT" SO_INSTALL_MODE=755 install-shared-c]],
			{ SRC = src }
		)
		sh.run(
			[[sed "s/VERSION/$VER/" "$PKGLUADIR/files/mupdf.pc" | install -Dm644 /dev/stdin "$ROOT/usr/lib/pkgconfig/mupdf.pc"]],
			{ VER = version }
		)
		if sub == "main" then
			files.keep({ "usr/lib/libmupdf.so.*" })
		else
			files.keep({ "usr/include", "usr/lib/libmupdf.so", "usr/lib/pkgconfig" })
		end
	elseif sub == "tools" then
		sh.run([[
			install -Dm755 "$OUT/mupdf-x11-curl" "$ROOT/usr/bin/mupdf-x11-curl"
			install -Dm755 "$OUT/mutool" "$ROOT/usr/bin/mutool"
			install -Dm755 "$OUT/muraster" "$ROOT/usr/bin/muraster"
			install -Dm644 "$SRC/docs/man/mutool.1" "$ROOT/usr/share/man/man1/mutool.1"
		]], { SRC = src, OUT = out })
	elseif sub == "viewer" or sub == "gl" then
		local bin = sub == "viewer" and "mupdf" or "mupdf-gl"
		local built = sub == "viewer" and "mupdf-x11" or "mupdf-gl"
		sh.run([[
			install -Dm755 "$OUT/$BUILT" "$ROOT/usr/bin/$BIN"
			install -Dm644 "$SRC/docs/man/mupdf.1" "$ROOT/usr/share/man/man1/$BIN.1"
			sed "s/^Exec=mupdf /Exec=$BIN /; s/^TryExec=mupdf\$/TryExec=$BIN/" "$PKGLUADIR/files/mupdf.desktop" \
				| install -Dm644 /dev/stdin "$ROOT/usr/share/applications/$BIN.desktop"
			install -Dm644 "$PKGLUADIR/files/mupdf.xpm" "$ROOT/usr/share/pixmaps/$BIN.xpm"
			sed -i "s/^Icon=mupdf\$/Icon=$BIN/" "$ROOT/usr/share/applications/$BIN.desktop"
		]], { SRC = src, OUT = out, BIN = bin, BUILT = built })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			so="$ROOT/usr/lib/libmupdf.so.28"
			readelf -d "$so" | grep -q 'SONAME.*libmupdf.so.28'
			for n in libfreetype libharfbuzz libjbig2dec libopenjp2 libgumbo libtesseract; do
				readelf -d "$so" | grep -q "NEEDED.*$n"
			done
		]],
		dev = [[
			test -f "$ROOT/usr/include/mupdf/fitz.h"
			grep -q "^Version: $VER" "$ROOT/usr/lib/pkgconfig/mupdf.pc"
		]],
		-- mutool makes a PDF, renders it with draw and muraster, and reads
		-- it back with info (the library from the build tree).
		tools = [[
			export LD_LIBRARY_PATH="$PWD/$SRC/build/shared-release"
			mt="$ROOT/usr/bin/mutool"
			d="$(mktemp -d "$PWD/mupdf-test.XXXXXX")"
			printf '%s\n' '%%MediaBox 0 0 200 100' 'BT /F1 24 Tf 20 40 Td (Zoi) Tj ET' > "$d/page.txt"
			"$mt" create -o "$d/t.pdf" "$d/page.txt"
			"$mt" info "$d/t.pdf" | grep -q 'Pages: 1'
			"$mt" draw -q -o "$d/t.png" "$d/t.pdf" 1
			head -c 8 "$d/t.png" | od -An -tx1 | grep -q '89 50 4e 47'
			"$ROOT/usr/bin/muraster" -o "$d/t.pgm" "$d/t.pdf"
			test -s "$d/t.pgm"
			rm -rf "$d"
		]],
		viewer = [[
			readelf -d "$ROOT/usr/bin/mupdf" | grep -q 'NEEDED.*libX11'
			desktop-file-validate "$ROOT/usr/share/applications/mupdf.desktop"
		]],
		gl = [[
			readelf -d "$ROOT/usr/bin/mupdf-gl" | grep -q 'NEEDED.*libglut'
			grep -q '^Exec=mupdf-gl ' "$ROOT/usr/share/applications/mupdf-gl.desktop"
			desktop-file-validate "$ROOT/usr/share/applications/mupdf-gl.desktop"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end

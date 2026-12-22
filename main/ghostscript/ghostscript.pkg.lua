local version = ZOI.VERSION or "10.08.1"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Arch Linux's PKGBUILD and Gentoo's Manifest (sha512) for
-- upstream's release tarball. Upstream publishes no signature.
local sha512 =
	"e299d97805904fbc89931ec267302022fb3369635898810965af0530d055d55137726665d57b6179216aa206618c50c2075dd2d3d64955baf3883e914a8c8afa"

-- The PostScript and PDF interpreter, as Arch Linux builds it: the shared
-- libgs with gs, every printer driver, the X11 devices, IJS, CUPS (the
-- cups and pwgraster devices), fontconfig, OpenJPEG and libpaper, and the
-- system's jbig2dec, libjpeg, Little CMS, libpng, libtiff and zlib (Arch
-- Linux's prepare() deletes the bundled copies; FreeType stays the bundled
-- one, as Arch Linux, FS#56849). The bundled Tesseract and Leptonica (OCR
-- devices) and gpdl are removed, and the CMaps come from poppler-data, as
-- in Arch Linux. Debian's patch (patches/, the same sha512 as in Arch
-- Linux's PKGBUILD) lets the build timestamp be set from outside. C is
-- built as gnu17 (upstream's custom bool clashes with C23's keyword).
-- PDF passwords go through libidn's SASLprep (@main/libidn), as in Arch
-- Linux. Split into main (libgs, gs and the scripts, the resources and
-- manual pages), dev (headers and the .so link) and gtk (gsx, gs with a
-- GTK 3 display window, which Arch Linux ships in ghostscript with GTK 3
-- optional).

metadata({
	name = "ghostscript",
	repo = "main",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "Interpreter for the PostScript language and PDF",
	website = "https://www.ghostscript.com/",
	git = "https://git.ghostscript.com/?p=ghostpdl.git",
	license = "AGPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Artifex Software",
		website = "https://www.ghostscript.com/",
	},
	sub_packages = { "main", "dev", "gtk" },
	main_subs = { "main" },
	sub_bins = {
		main = {
			"dvipdf",
			"eps2eps",
			"ghostscript",
			"gs",
			"gsbj",
			"gsdj",
			"gsdj500",
			"gslj",
			"gslp",
			"gsnd",
			"pdf2dsc",
			"pdf2ps",
			"pf2afm",
			"pfbtopfa",
			"pphs",
			"printafm",
			"ps2ascii",
			"ps2epsi",
			"ps2pdf",
			"ps2pdf12",
			"ps2pdf13",
			"ps2pdf14",
			"ps2pdfwr",
			"ps2ps",
			"ps2ps2",
		},
		dev = {},
		gtk = { "gsx" },
	},
	sub_provides = {
		main = { "libgs.so" },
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
			libs = { "libgs.so.10" },
			commands = { "gs", "ps2pdf" },
			hints = { dnf = "ghostscript", pacman = "ghostscript", apt = "ghostscript" },
		},
	},
	tags = { "c", "postscript", "pdf", "printing", "interpreter" },
	sources = {
		{
			url = "https://github.com/ArtifexSoftware/ghostpdl-downloads/releases/download/gs"
				.. version:gsub("%.", "")
				.. "/ghostscript-"
				.. version
				.. ".tar.xz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/fontconfig",
					"zoi:@core/gcc",
					"zoi:@core/lcms2:dev",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libpng",
					"zoi:@core/libtiff:dev",
					"zoi:@core/make",
					"zoi:@core/openjpeg2:dev",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxext:dev",
					"zoi:@core/xorg/libxt:dev",
					"zoi:@core/zlib",
					"zoi:@main/cups:dev",
					"zoi:@main/ijs:dev",
					"zoi:@main/jbig2dec:dev",
					"zoi:@main/gnome/gtk3:dev",
					"zoi:@main/libidn",
					"zoi:@main/libpaper:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					-- The wrapper scripts.
					"zoi:@core/bash",
					"zoi:@core/fontconfig",
					"zoi:@core/glibc",
					"zoi:@core/lcms2",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libpng",
					"zoi:@core/libtiff",
					"zoi:@core/openjpeg2",
					"zoi:@core/xorg/libx11",
					"zoi:@core/xorg/libxext",
					"zoi:@core/xorg/libxt",
					"zoi:@core/zlib",
					"zoi:@main/cups:libs",
					"zoi:@main/ijs",
					"zoi:@main/jbig2dec",
					"zoi:@main/libidn",
					"zoi:@main/libpaper",
					"zoi:@main/poppler-data",
				},
				optional = {
					"zoi:@main/ghostscript:gtk: gsx, gs with a GTK 3 display window",
				},
			},
			dev = {
				required = {
					"zoi:@main/ghostscript",
				},
			},
			gtk = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@main/cairo",
					"zoi:@main/ghostscript",
					"zoi:@main/gnome/gtk3",
				},
			},
		},
	},
})

local src = "ghostscript-" .. version
local dev_files = { "usr/include", "usr/lib/libgs.so" }
local gtk_files = { "usr/bin/gsx" }

function prepare()
	once.run("prepared", function()
		-- Arch Linux's prepare(): no OCR sources, the system's libraries
		-- instead of the bundled ones, no gpdl, and poppler-data's CMaps.
		sh.run(
			[[
			cd "$SRC"
			rm -r tesseract leptonica
			rm -r cups/libs ijs jbig2dec jpeg lcms2mt libpng openjpeg tiff zlib
			rm -rf gpdl
			rm -r Resource/CMap
			patch -Np1 -i "$PKGLUADIR/patches/2010_add_build_timestamp_setting.patch"
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		sh.run(
			[[
			cd "$SRC"
			export CFLAGS="${CFLAGS:-} -std=gnu17"
			./configure --prefix=/usr \
				--with-ijs \
				--with-jbig2dec \
				--with-x \
				--with-drivers=ALL \
				--with-fontpath=/usr/share/fonts/gsfonts \
				--without-versioned-path \
				--enable-fontconfig \
				--enable-freetype \
				--enable-openjpeg \
				--enable-cups \
				--with-system-libtiff \
				--with-libpaper \
				--with-libidn \
				--enable-gtk \
				--disable-compile-inits
			make -j"$(nproc)" so
		]],
			{ SRC = src }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Arch Linux's package().
	sh.run(
		[[
		make -C "$SRC" -j1 DESTDIR="$ROOT" soinstall
		# gsc would collide with Gambit's.
		mv "$ROOT/usr/bin/gsc" "$ROOT/usr/bin/gs"
		ln -s gs "$ROOT/usr/bin/ghostscript"
		ln -s gs.1 "$ROOT/usr/share/man/man1/ghostscript.1"
		rm "$ROOT/usr/bin/lprsetup.sh" "$ROOT/usr/bin/unix-lpr.sh"
		ln -s /usr/share/poppler/cMap "$ROOT/usr/share/ghostscript/Resource/CMap"
	]],
		{ SRC = src }
	)
	if sub == "main" then
		files.remove(dev_files)
		files.remove(gtk_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "gtk" then
		files.keep(gtk_files)
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- No test suite in the release: gs renders a PostScript page to PNG
		-- and PDF with the staged library and resources, reads the text back
		-- from the PDF, and lists the IJS and CUPS devices.
		main = [[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			res="$ROOT/usr/share/ghostscript/Resource/"
			gs() { "$ROOT/usr/bin/gs" -I"$lib" -sGenericResourceDir="$res" "$@"; }
			lib="$ROOT/usr/share/ghostscript/Resource/Init:$ROOT/usr/share/ghostscript/lib:$ROOT/usr/share/ghostscript/Resource/Font:$ROOT/usr/share/ghostscript/fonts"
			test -e "$ROOT/usr/lib/libgs.so.10"
			for lib_name in libjbig2dec libijs libcups libpaper libtiff libopenjp2 liblcms2 libidn; do
				readelf -d "$ROOT/usr/lib/libgs.so.10" | grep -q "$lib_name"
			done
			gs --version | grep -q "$VER"
			printf '%%!PS\n/Helvetica findfont 24 scalefont setfont 72 720 moveto (Zoi) show\n0 0 1 setrgbcolor 72 600 200 50 rectfill showpage\n' > gs-test.ps
			gs -dSAFER -dBATCH -dNOPAUSE -q -sDEVICE=png16m -r72 -o gs-test.png gs-test.ps
			head -c 8 gs-test.png | grep -q 'PNG'
			gs -dSAFER -dBATCH -dNOPAUSE -q -sDEVICE=pdfwrite -o gs-test.pdf gs-test.ps
			head -c 5 gs-test.pdf | grep -q '%PDF'
			gs -dSAFER -dBATCH -dNOPAUSE -q -sDEVICE=txtwrite -o - gs-test.pdf | grep -q 'Zoi'
			gs -h | grep -q 'ijs'
			gs -h | grep -q 'cups'
			test -L "$ROOT/usr/share/ghostscript/Resource/CMap"
			test ! -e "$ROOT/usr/bin/gsx"
		]],
		-- gsx needs a display; it links GTK 3 and the shared libgs.
		gtk = [[
			readelf -d "$ROOT/usr/bin/gsx" | grep -qF '[libgtk-3.so.0]'
			readelf -d "$ROOT/usr/bin/gsx" | grep -qF '[libgs.so.10]'
		]],
		dev = [[
			test -f "$ROOT/usr/include/ghostscript/iapi.h"
			test -L "$ROOT/usr/lib/libgs.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end

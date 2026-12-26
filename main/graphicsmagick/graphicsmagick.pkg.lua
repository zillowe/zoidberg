local version = ZOI.VERSION or "1.3.50"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball, pinned by hash: it matches Alpine Linux's
-- APKBUILD (sha512); Arch Linux's sha256sums list the same file. Arch
-- Linux lists no signing key for it.
local sha512 =
	"1deb57419c645cb93ac140d9f2202fd392601779fcfac7959b53e4c052417d75329973725eeef2722b42082728eab4552b3aba25ba67988261aedcf750f36a86"

-- As Arch Linux builds it: Q16, threads and OpenMP, coder modules loaded
-- with libltdl, Magick++, PerlMagick, and the delegates Arch Linux builds
-- with: bzip2, FreeType, HEIF (libheif), JPEG, JPEG 2000 (jasper), JPEG XL,
-- Little CMS, LZMA, PNG, TIFF, WebP, WMF (libwmf), X11, libxml2 (MSL, SVG,
-- URL), zlib and zstd, with
-- Ghostscript (the gs program, not linked) for PostScript and PDF, and the
-- URW base35 OpenType fonts of @main/fonts/gsfonts for the standard
-- PostScript fonts. JBIG and libzip stay off as in Arch Linux.
-- timg decodes images with it.
-- Split into main (the libraries, gm, the coder and filter modules and
-- the configuration), dev (headers, .so links, pkg-config files and the
-- *-config scripts), perl (PerlMagick, part of Arch Linux's
-- graphicsmagick) and docs (the HTML documentation).

metadata({
	name = "graphicsmagick",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Image processing system: the gm program, the GraphicsMagick and Magick++ libraries",
	website = "http://www.graphicsmagick.org/",
	git = "https://foss.heptapod.net/graphicsmagick/graphicsmagick",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "GraphicsMagick Group",
		website = "http://www.graphicsmagick.org/",
	},
	sub_packages = { "main", "dev", "perl", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = { "gm" },
		dev = { "GraphicsMagick-config", "GraphicsMagick++-config", "GraphicsMagickWand-config" },
		perl = {},
		docs = {},
	},
	sub_provides = {
		main = {
			"libGraphicsMagick.so",
			"libGraphicsMagick++.so",
			"libGraphicsMagickWand.so",
		},
		dev = {},
		perl = {},
		docs = {},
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
			libs = { "libGraphicsMagick.so.3", "libGraphicsMagickWand.so.2" },
			commands = { "gm" },
			hints = { dnf = "GraphicsMagick", pacman = "graphicsmagick", apt = "graphicsmagick" },
		},
	},
	tags = { "c", "c++", "image", "graphics", "conversion", "cli" },
	sources = {
		{
			-- SourceForge often sends CI another file.
			url = {
				"https://downloads.sourceforge.net/project/graphicsmagick/graphicsmagick/"
					.. version
					.. "/GraphicsMagick-"
					.. version
					.. ".tar.xz",
				"https://distfiles.macports.org/GraphicsMagick/GraphicsMagick-" .. version .. ".tar.xz",
			},
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bzip2",
					"zoi:@core/freetype2",
					"zoi:@core/gcc",
					"zoi:@core/lcms2:dev",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libjxl:dev",
					"zoi:@core/libpng",
					"zoi:@core/libtiff:dev",
					"zoi:@core/libtool",
					"zoi:@core/libwebp:dev",
					"zoi:@core/libxml2",
					"zoi:@core/make",
					"zoi:@core/perl",
					"zoi:@core/pkgconf",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxext:dev",
					"zoi:@core/xz",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
					"zoi:@main/jasper:dev",
					"zoi:@main/libheif:dev",
					"zoi:@main/libwmf:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/bzip2",
					"zoi:@core/freetype2",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libgomp",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/lcms2",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libpng",
					"zoi:@core/libtiff",
					"zoi:@core/libtool",
					"zoi:@core/libwebp",
					"zoi:@core/libxml2",
					"zoi:@core/xorg/libx11",
					"zoi:@core/xorg/libxext",
					"zoi:@core/xz",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
				},
				-- The coder modules of these formats load them; without
				-- one, only that format is missing (Arch Linux's
				-- optdepends).
				optional = {
					"zoi:@core/libjxl: JPEG XL support",
					"zoi:@main/fonts/gsfonts: the standard PostScript fonts",
					"zoi:@main/ghostscript: PostScript and PDF support",
					"zoi:@main/jasper: JPEG 2000 support",
					"zoi:@main/libheif: HEIF and AVIF support",
					"zoi:@main/libwmf: WMF support",
				},
			},
			dev = {
				required = {
					"zoi:@main/graphicsmagick",
				},
			},
			perl = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/perl",
					"zoi:@main/graphicsmagick",
				},
			},
			docs = {},
		},
	},
})

local src = "GraphicsMagick-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libGraphicsMagick.so",
	"usr/lib/libGraphicsMagick++.so",
	"usr/lib/libGraphicsMagickWand.so",
	"usr/lib/pkgconfig",
	"usr/bin/*-config",
	"usr/share/man/man1/*-config.1*",
}
local perl_files = { "usr/lib/perl5", "usr/share/man/man3" }
local docs_files = { "usr/share/doc" }

function build()
	once.run("built", function()
		-- Arch Linux's prepare() and configure options, less the
		-- delegates Zoidberg lacks.
		sh.run(
			[[
			cd "$SRC"
			sed -e "s:freetype_config='':freetype_config='/usr/bin/pkg-config freetype2':g" -i configure
			./configure \
				--prefix=/usr \
				--enable-shared \
				--disable-static \
				--with-modules \
				--with-perl \
				--with-quantum-depth=16 \
				--with-magick_plus_plus \
				--with-threads \
				--with-urwbase35otf-font-dir=/usr/share/fonts/gsfonts \
				--with-heif \
				--with-jxl \
				--with-lcms2 \
				--with-webp \
				--with-xml \
				--with-zstd \
				--without-gs \
				--without-jbig \
				--with-jp2 \
				--without-libzip \
				--without-mpeg2 \
				--with-wmf
			sed -i -e 's/ -shared / -Wl,-O1,--as-needed\0/g' libtool
			make -j"$(nproc)"
		]],
			{ SRC = src }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Arch Linux's package(): PerlMagick is built against the staged
	-- libraries, so that no build path ends up in its RUNPATH. The
	-- libraries' libtool archives are dropped (the modules' stay: libltdl
	-- reads them).
	sh.run(
		[[
		make -C "$SRC" DESTDIR="$ROOT" install
		cd "$SRC/PerlMagick"
		sed -i -e "s:'LDDLFLAGS'  => \"\(.*\)\":'LDDLFLAGS'  => \"-L$ROOT/usr/lib \1\":" Makefile.PL
		perl Makefile.PL INSTALLDIRS=vendor PREFIX=/usr DESTDIR="$ROOT"
		sed -i -e "s/LDLOADLIBS =/LDLOADLIBS = -lGraphicsMagick/" Makefile
		make
		make install
		rm -f "$ROOT"/usr/lib/*.la
		find "$ROOT/usr/lib/perl5" -name perllocal.pod -delete
		find "$ROOT/usr/lib/perl5" -name .packlist -delete
	]],
		{ SRC = src }
	)
	if sub == "main" then
		files.remove(dev_files)
		files.remove(perl_files)
		files.remove(docs_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "perl" then
		files.keep(perl_files)
	elseif sub == "docs" then
		files.keep(docs_files)
	end

	zlicense(src .. "/Copyright.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests, then the staged gm lists the features it was
		-- built with and converts between the formats.
		main = [[
			make -C "$SRC" check
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			export MAGICK_CONFIGURE_PATH="$ROOT/usr/lib/GraphicsMagick-$VER/config"
			export MAGICK_CODER_MODULE_PATH="$ROOT/usr/lib/GraphicsMagick-$VER/modules-Q16/coders"
			export MAGICK_FILTER_MODULE_PATH="$ROOT/usr/lib/GraphicsMagick-$VER/modules-Q16/filters"
			gm="$ROOT/usr/bin/gm"
			"$gm" version > gm-version.txt
			grep -q "GraphicsMagick $VER" gm-version.txt
			for f in 'Native Thread Safe' 'Large Memory (> 32 bit)' BZIP FreeType \
				'HEIF/HVEC ("HEIC")' JPEG JPEG-2000 'JPEG XL' 'Little CMS' 'Loadable Modules' \
				OpenMP PNG TIFF WebP WMF X11 XML ZLIB; do
				grep -qF "$(printf '  %-26s yes' "$f")" gm-version.txt || { echo "missing feature: $f" >&2; exit 1; }
			done
			"$gm" convert -list format > gm-formats.txt
			for f in HEIF JP2 JXL MSL SVG WEBP WMF; do
				grep -q "^ *$f " gm-formats.txt || { echo "missing format: $f" >&2; exit 1; }
			done
			"$gm" convert -size 64x32 gradient:red-blue gm-test.png
			for fmt in jpg jp2 webp tif jxl bmp gif ppm; do
				"$gm" convert gm-test.png "gm-test.$fmt"
				test "$("$gm" identify -format '%wx%h' "gm-test.$fmt")" = 64x32
			done
			printf '<svg xmlns="http://www.w3.org/2000/svg" width="20" height="10"><rect width="20" height="10" fill="red"/></svg>' > gm-test.svg
			test "$("$gm" identify -format '%wx%h' gm-test.svg)" = 20x10
			rm -f gm-version.txt gm-formats.txt gm-test.*
		]],
		dev = [[
			test -f "$ROOT/usr/include/GraphicsMagick/magick/api.h"
			test -f "$ROOT/usr/include/GraphicsMagick/Magick++.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" GraphicsMagick GraphicsMagick++ GraphicsMagickWand
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion GraphicsMagick)" = "$VER"
		]],
		-- PerlMagick (Graphics::Magick) loads from the staged vendor
		-- directory.
		perl = [[
			vendorarch="$(perl -MConfig -e 'print $Config{vendorarch}')"
			LD_LIBRARY_PATH="$PWD/$SRC/magick/.libs" \
				perl -I"$ROOT$vendorarch" -MGraphics::Magick -e 'print Graphics::Magick->new->Get("version")' | grep -q 'GraphicsMagick'
		]],
		docs = [[test -s "$ROOT/usr/share/doc/GraphicsMagick/www/index.html"]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end

local version = ZOI.VERSION or "7.1.2.39"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Fedora's sources file
-- (sha512). Its signature (.asc, by Dirk Lemstra, whom
-- Arch Linux lists) is not checked: the key is not on the public
-- keyservers, so it cannot be pinned here.
local sha512 =
	"f0a2f1336888f7487beec2db7070aefa8338afce176e2133017cd5cb156cdc3e750db71a1d4ea361604dc4d21f14813c2d8643ec8d2e10039fd2b5f09ffdb27f"
-- ImageMagick writes 7.1.2-N; the version here is 7.1.2.N, as Arch Linux's.
local upstream_version = version:gsub("^(%d+%.%d+%.%d+)%.(%d+)$", "%1-%2")
local series = version:match("^(%d+%.%d+%.%d+)")

-- As Arch Linux builds it: Q16 HDRI, OpenMP, OpenCL (ocl-icd), coder
-- modules loaded with libltdl, PerlMagick, and the delegates Zoidberg has:
-- bzip2, cairo, DjVu (djvulibre), FFTW, fontconfig and FreeType, GLib, HEIF
-- and AVIF (libheif), JBIG (jbigkit), JPEG, JPEG XL, Little CMS, Liquid
-- Rescale, LZMA, OpenEXR, OpenJPEG, OpenRaster (libzip), Pango, PNG, raqm,
-- RAW (libraw), SVG (librsvg), TIFF, Ultra HDR (libultrahdr), WebP, WMF
-- (libwmf), X11, libxml2 and zlib, with
-- Ghostscript as the PostScript and PDF delegate (gs, not linked:
-- --without-gslib, as Arch Linux). The fonts are DejaVu and the
-- Ghostscript (URW) fonts, as Arch Linux. PerlMagick's RPATH is removed
-- with patchelf (Arch Linux uses chrpath, not packaged).
-- Split into main (the libraries, the coder and filter modules, the
-- configuration and the programs), dev (headers, .so links, pkg-config
-- files and the *-config scripts) and perl (PerlMagick, part of Arch
-- Linux's imagemagick).

metadata({
	name = "imagemagick",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Image viewing, conversion and manipulation programs and libraries",
	website = "https://imagemagick.org/",
	git = "https://github.com/ImageMagick/ImageMagick",
	license = "ImageMagick",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "ImageMagick Studio LLC",
		website = "https://imagemagick.org/",
	},
	sub_packages = { "main", "dev", "perl" },
	main_subs = { "main" },
	sub_bins = {
		main = {
			"animate",
			"compare",
			"composite",
			"conjure",
			"convert",
			"display",
			"identify",
			"import",
			"magick",
			"magick-script",
			"mogrify",
			"montage",
			"stream",
		},
		dev = { "Magick++-config", "MagickCore-config", "MagickWand-config" },
		perl = {},
	},
	sub_provides = {
		main = {
			"libMagickCore-7.Q16HDRI.so",
			"libMagickWand-7.Q16HDRI.so",
			"libMagick++-7.Q16HDRI.so",
		},
		dev = {},
		perl = {},
	},
	sub_backup = {
		main = {
			"${usrroot}/etc/ImageMagick-7/colors.xml",
			"${usrroot}/etc/ImageMagick-7/delegates.xml",
			"${usrroot}/etc/ImageMagick-7/log.xml",
			"${usrroot}/etc/ImageMagick-7/mime.xml",
			"${usrroot}/etc/ImageMagick-7/policy.xml",
			"${usrroot}/etc/ImageMagick-7/quantization-table.xml",
			"${usrroot}/etc/ImageMagick-7/thresholds.xml",
			"${usrroot}/etc/ImageMagick-7/type.xml",
			"${usrroot}/etc/ImageMagick-7/type-dejavu.xml",
			"${usrroot}/etc/ImageMagick-7/type-ghostscript.xml",
		},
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
			libs = { "libMagickCore-7.Q16HDRI.so.10", "libMagickWand-7.Q16HDRI.so.10" },
			commands = { "magick" },
			hints = { dnf = "ImageMagick", pacman = "imagemagick", apt = "imagemagick" },
		},
	},
	tags = { "c", "image", "graphics", "conversion", "cli" },
	sources = {
		{
			url = {
				"https://imagemagick.org/archive/releases/ImageMagick-" .. upstream_version .. ".tar.xz",
				"https://download.imagemagick.org/archive/releases/ImageMagick-" .. upstream_version .. ".tar.xz",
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
					"zoi:@core/fftw:dev",
					"zoi:@core/fontconfig",
					"zoi:@core/freetype2",
					"zoi:@core/gcc",
					"zoi:@core/glib2",
					"zoi:@core/glib2:dev",
					"zoi:@core/jbigkit:dev",
					"zoi:@core/lcms2:dev",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libjxl:dev",
					"zoi:@core/libpng",
					"zoi:@core/libtiff:dev",
					"zoi:@core/libtool",
					"zoi:@core/libwebp:dev",
					"zoi:@core/libxml2",
					"zoi:@core/make",
					"zoi:@core/ocl-icd:dev",
					"zoi:@core/opencl-headers",
					"zoi:@core/openjpeg2:dev",
					"zoi:@core/patchelf",
					"zoi:@core/perl",
					"zoi:@core/pkgconf",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxext:dev",
					"zoi:@core/xorg/libxt:dev",
					"zoi:@core/xz",
					"zoi:@core/zlib",
					"zoi:@main/cairo:dev",
					"zoi:@main/djvulibre:dev",
					-- Fonts for upstream's tests (Arch Linux's checkdepends).
					"zoi:@main/fonts/gsfonts",
					"zoi:@main/fonts/ttf-dejavu",
					"zoi:@main/ghostscript",
					"zoi:@main/libheif:dev",
					"zoi:@main/liblqr:dev",
					"zoi:@main/libraqm:dev",
					"zoi:@main/libraw:dev",
					"zoi:@main/librsvg:dev",
					"zoi:@main/libultrahdr:dev",
					"zoi:@main/libwmf:dev",
					"zoi:@main/libzip:dev",
					"zoi:@main/openexr:dev",
					"zoi:@main/pango:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/bzip2",
					"zoi:@core/fftw:libs",
					"zoi:@core/fontconfig",
					"zoi:@core/freetype2",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libgomp",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/lcms2",
					"zoi:@core/libpng",
					"zoi:@core/libtool",
					"zoi:@core/libxml2",
					"zoi:@core/xorg/libx11",
					"zoi:@core/xorg/libxext",
					"zoi:@core/xz",
					"zoi:@core/zlib",
					"zoi:@main/cairo",
					"zoi:@main/liblqr",
					"zoi:@main/libraqm",
				},
				-- The coder modules of these formats load them; without
				-- one, only that format is missing (Arch Linux's
				-- optdepends).
				optional = {
					"zoi:@core/jbigkit: JBIG support",
					"zoi:@core/libjpeg-turbo: JPEG support",
					"zoi:@core/libjxl: JPEG XL support",
					"zoi:@core/libtiff: TIFF support",
					"zoi:@core/libwebp: WebP support",
					"zoi:@core/ocl-icd: OpenCL acceleration",
					"zoi:@core/openjpeg2: JPEG 2000 support",
					"zoi:@main/djvulibre: DjVu support",
					"zoi:@main/ghostscript: PostScript and PDF support",
					"zoi:@main/libheif: HEIF and AVIF support",
					"zoi:@main/libraw: camera RAW and DNG support",
					"zoi:@main/librsvg: SVG support",
					"zoi:@main/libultrahdr: Ultra HDR support",
					"zoi:@main/libwmf: WMF support",
					"zoi:@main/libzip: OpenRaster support",
					"zoi:@main/openexr: OpenEXR support",
					"zoi:@main/pango: text rendering (pango: coder)",
				},
			},
			dev = {
				required = {
					"zoi:@main/imagemagick",
				},
			},
			perl = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/perl",
					"zoi:@main/imagemagick",
				},
			},
		},
	},
})

local src = "ImageMagick-" .. upstream_version
local dev_files = {
	"usr/include",
	"usr/lib/libMagickCore-7.Q16HDRI.so",
	"usr/lib/libMagickWand-7.Q16HDRI.so",
	"usr/lib/libMagick++-7.Q16HDRI.so",
	"usr/lib/pkgconfig",
	"usr/bin/*-config",
}
local perl_files = { "usr/lib/perl5", "usr/share/man/man3" }

function build()
	once.run("built", function()
		-- Arch Linux's configure options.
		sh.run(
			[[
			cd "$SRC"
			./configure \
				--prefix=/usr \
				--sysconfdir=/etc \
				--enable-shared \
				--disable-static \
				--with-dejavu-font-dir=/usr/share/fonts/TTF \
				--with-gs-font-dir=/usr/share/fonts/gsfonts \
				PSDelegate=/usr/bin/gs \
				XPSDelegate=/usr/bin/gxps \
				PCLDelegate=/usr/bin/gpcl6 \
				--enable-hdri \
				--enable-opencl \
				--without-gslib \
				--with-fftw \
				--with-heic \
				--with-jbig \
				--with-jxl \
				--with-lqr \
				--with-modules \
				--with-openexr \
				--with-openjp2 \
				--with-pango \
				--with-perl \
				--with-perl-options='INSTALLDIRS=vendor INSTALL_BASE=' \
				--with-raqm \
				--with-raw \
				--with-rsvg \
				--with-webp \
				--with-xml \
				--with-djvu \
				--with-wmf \
				--with-uhdr \
				--with-zip \
				--without-autotrace \
				--without-dps \
				--without-fpx \
				--without-gcc-arch \
				--without-gvc
			sed -i -e 's/ -shared / -Wl,-O1,--as-needed\0/g' libtool
			make -j"$(nproc)"
		]],
			{ SRC = src }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Arch Linux's package(): the Apple, URW base35 and Windows font maps
	-- are dropped, as are the libraries' libtool archives (the modules'
	-- stay: libltdl reads them).
	sh.run(
		[[
		make -C "$SRC" DESTDIR="$ROOT" install
		find "$ROOT/usr/lib/perl5" -name '*.so' -exec patchelf --remove-rpath {} +
		rm "$ROOT"/etc/ImageMagick-7/type-apple.xml \
			"$ROOT"/etc/ImageMagick-7/type-urw-base35.xml \
			"$ROOT"/etc/ImageMagick-7/type-windows.xml
		rm "$ROOT"/usr/lib/*.la
		find "$ROOT/usr/lib/perl5" -name perllocal.pod -delete
		find "$ROOT/usr/lib/perl5" -name .packlist -delete
	]],
		{ SRC = src }
	)
	if sub == "main" then
		files.remove(dev_files)
		files.remove(perl_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "perl" then
		files.keep(perl_files)
	end

	zlicense(src .. "/LICENSE.md")
	zlicense(src .. "/NOTICE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (Arch Linux's check(), with more open files;
		-- without SOURCE_DATE_EPOCH, which cli-fx.tap does not expect,
		-- upstream's 3e719e04f2), then the staged magick lists the
		-- delegates it was built with and converts between them.
		main = [[
			(ulimit -n 4096 2>/dev/null || true; env -u SOURCE_DATE_EPOCH make -C "$SRC" check)
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			export MAGICK_CONFIGURE_PATH="$ROOT/etc/ImageMagick-7:$ROOT/usr/lib/ImageMagick-$SERIES/config-Q16HDRI"
			export MAGICK_CODER_MODULE_PATH="$ROOT/usr/lib/ImageMagick-$SERIES/modules-Q16HDRI/coders"
			export MAGICK_CODER_FILTER_PATH="$ROOT/usr/lib/ImageMagick-$SERIES/modules-Q16HDRI/filters"
			magick="$ROOT/usr/bin/magick"
			"$magick" -version | grep -q "$UPVER"
			delegates="$("$magick" -version | sed -n 's/^Delegates (built-in): //p')"
			for d in bzlib cairo djvu fftw fontconfig freetype heic jbig jng jp2 jpeg jxl lcms lqr lzma openexr pangocairo png raqm raw rsvg tiff uhdr webp wmf x xml zip zlib; do
				echo " $delegates " | grep -q " $d " || { echo "missing delegate: $d" >&2; exit 1; }
			done
			"$magick" -size 64x32 gradient:red-blue im-test.png
			for fmt in jpg webp tif jxl avif exr jp2; do
				"$magick" im-test.png "im-test.$fmt"
				test "$("$magick" identify -format '%wx%h' "im-test.$fmt")" = 64x32
			done
			printf '<svg xmlns="http://www.w3.org/2000/svg" width="20" height="10"><rect width="20" height="10" fill="red"/></svg>' > im-test.svg
			test "$("$magick" identify -format '%wx%h' im-test.svg)" = 20x10
			"$magick" -size 200x50 -font DejaVu-Sans pango:'Zoi' im-text.png
			test -s im-text.png
		]],
		dev = [[
			test -f "$ROOT/usr/include/ImageMagick-7/MagickCore/MagickCore.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" MagickWand MagickCore Magick++
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion MagickCore)" = "$SERIES"
		]],
		-- PerlMagick loads from the staged vendor directory.
		perl = [[
			vendorarch="$(perl -MConfig -e 'print $Config{vendorarch}')"
			LD_LIBRARY_PATH="$PWD/$SRC/MagickCore/.libs:$PWD/$SRC/MagickWand/.libs" \
				perl -I"$ROOT$vendorarch" -MImage::Magick -e 'print Image::Magick->new->Get("version")' | grep -q 'ImageMagick'
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, SERIES = series, UPVER = upstream_version })
	end
	return true
end

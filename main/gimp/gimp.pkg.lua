local version = ZOI.VERSION or "3.2.8"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GIMP's release tarball (download.gimp.org; it carries the gimp-data
-- submodule Arch Linux checks out separately); the hash matches Fedora's
-- sources file (sha512). Upstream signs nothing (Arch Linux builds the
-- git tag).
local sha512 =
	"6efb9f7a996726ba8bfd39540865ec5c48706babba3e4b8d5531d72f71f6245c2e1679111773686512fdeff3c996d76aba5bc169810e8bff73c6f9a34dc5b066"
local series = version:match("^(%d+%.%d+)")

-- GIMP, the GNU Image Manipulation Program, version 3 (GTK 3, on GEGL and
-- babl), as Arch Linux builds it, every feature on: OpenMP, OpenEXR,
-- HEIF/AVIF, JPEG XL, JPEG 2000, WebP, MNG, QOI, WMF, FITS (cfitsio),
-- PostScript/PDF import through Ghostscript and Poppler (with
-- poppler-data), SVG (librsvg), TIFF, XPM, ASCII art (aalib), cairo PDF
-- export, printing, the ALSA MIDI and Linux input controllers, gudev,
-- libunwind backtraces, MyPaint brushes (libmypaint), the libgimp
-- introspection data with Vala, the Python 3 plug-ins (PyGObject and
-- pycairo) and the JavaScript plug-ins (GJS), the gi-docgen references
-- and bash completion. Updates are not checked (Arch's check-update=no).
-- As Arch Linux: the UI tests on Xvfb (headless-tests) are off, and the
-- desktop file's AppStream validation (it reaches the network) is cut
-- from desktop/meson.build; the unmaintained WebKit help browser and
-- TWAIN plug-ins stay off (their defaults); libbacktrace is not packaged,
-- so backtraces use libunwind only.
-- At run time GJS, Ghostscript, cfitsio, ALSA and gvfs (remote files)
-- are optional, as in Arch Linux; nothing from the GNOME desktop is
-- required. Upstream's tests run in test() (Arch Linux's check()).
-- Split into main (the programs, plug-ins, modules, data and libraries),
-- dev (libgimp's headers, .so links, pkg-config files, GIRs, vapis and
-- gimptool) and docs (the libgimp references).

metadata({
	name = "gimp",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "GNU Image Manipulation Program",
	website = "https://www.gimp.org/",
	git = "https://gitlab.gnome.org/GNOME/gimp",
	license = "GPL-3.0-or-later AND LGPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The GIMP Development Team",
		website = "https://www.gimp.org/",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = { "gimp", "gimp-3", "gimp-3.2", "gimp-console", "gimp-console-3", "gimp-console-3.2" },
		dev = { "gimptool", "gimptool-3", "gimptool-3.2" },
		docs = {},
	},
	sub_provides = {
		main = { "libgimp-3.0.so", "libgimpui-3.0.so" },
		dev = {},
		docs = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	ci = {
		-- A large build (the core, hundreds of plug-ins, the image data and
		-- the references): the largest runner, with a longer timeout.
		tags = {
			["linux-amd64"] = "saas-linux-2xlarge-amd64",
			linux = "saas-linux-2xlarge-amd64",
		},
		timeout = "5h",
	},
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			hints = { dnf = "gimp", pacman = "gimp", apt = "gimp" },
		},
	},
	tags = { "graphics", "raster", "image-editor", "gui", "gtk" },
	sources = {
		{
			url = {
				"https://download.gimp.org/gimp/v" .. series .. "/gimp-" .. version .. ".tar.xz",
				"https://src.fedoraproject.org/repo/pkgs/gimp/gimp-"
					.. version
					.. ".tar.xz/sha512/"
					.. sha512
					.. "/gimp-"
					.. version
					.. ".tar.xz",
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
					"zoi:@core/alsa/lib:dev",
					"zoi:@core/bash-completion",
					"zoi:@core/bzip2",
					"zoi:@core/fontconfig",
					"zoi:@core/freetype2",
					"zoi:@core/fribidi:dev",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/gi-docgen",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/harfbuzz",
					"zoi:@core/json-glib:dev",
					"zoi:@core/lcms2:dev",
					"zoi:@core/libarchive",
					"zoi:@core/libgudev",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libjxl:dev",
					"zoi:@core/libpng",
					"zoi:@core/libtiff:dev",
					"zoi:@core/libunwind",
					"zoi:@core/libwebp:dev",
					-- xsltproc, which meson.build requires
					"zoi:@core/libxslt",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/openjpeg2:dev",
					"zoi:@core/patch",
					"zoi:@core/perl",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/vala",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxcursor:dev",
					"zoi:@core/xorg/libxext",
					"zoi:@core/xorg/libxfixes",
					"zoi:@core/xorg/libxmu:dev",
					"zoi:@core/xorg/libxpm:dev",
					"zoi:@core/xz",
					"zoi:@core/zlib",
					"zoi:@main/aalib:dev",
					"zoi:@main/appstream:dev",
					"zoi:@main/babl:dev",
					"zoi:@main/cairo:dev",
					"zoi:@main/cfitsio:dev",
					"zoi:@main/gdk-pixbuf2:dev",
					"zoi:@main/gegl:dev",
					"zoi:@main/gexiv2:dev",
					"zoi:@main/ghostscript:dev",
					"zoi:@main/gnome/gjs",
					"zoi:@main/gnome/gtk3:dev",
					"zoi:@main/iso-codes",
					"zoi:@main/libheif:dev",
					"zoi:@main/libmng:dev",
					"zoi:@main/libmypaint:dev",
					"zoi:@main/librsvg:dev",
					"zoi:@main/libwmf:dev",
					"zoi:@main/mypaint-brushes",
					"zoi:@main/openexr:dev",
					"zoi:@main/pango:dev",
					"zoi:@main/poppler-data",
					"zoi:@main/poppler:dev",
					"zoi:@main/poppler:glib",
					"zoi:@main/python/pycairo",
					"zoi:@main/python/pygobject",
					"zoi:@main/qoi",
					"zoi:@main/shared-mime-info",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/bzip2",
					"zoi:@core/fontconfig",
					"zoi:@core/freetype2",
					"zoi:@core/fribidi",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libgomp",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/gobject-introspection:runtime",
					"zoi:@core/harfbuzz",
					"zoi:@core/hicolor-icon-theme",
					"zoi:@core/json-glib",
					"zoi:@core/lcms2",
					"zoi:@core/libarchive",
					"zoi:@core/libgudev",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libjxl",
					"zoi:@core/libpng",
					"zoi:@core/libtiff",
					"zoi:@core/libunwind",
					"zoi:@core/libwebp",
					"zoi:@core/openjpeg2",
					"zoi:@core/python",
					"zoi:@core/xorg/libx11",
					"zoi:@core/xorg/libxcursor",
					"zoi:@core/xorg/libxext",
					"zoi:@core/xorg/libxfixes",
					"zoi:@core/xorg/libxmu",
					"zoi:@core/xorg/libxpm",
					"zoi:@core/xz",
					"zoi:@core/zlib",
					"zoi:@main/aalib",
					"zoi:@main/appstream",
					"zoi:@main/babl",
					"zoi:@main/cairo",
					"zoi:@main/gdk-pixbuf2",
					"zoi:@main/gegl",
					"zoi:@main/gexiv2",
					"zoi:@main/gnome/gtk3",
					"zoi:@main/iso-codes",
					"zoi:@main/libheif",
					"zoi:@main/libmng",
					"zoi:@main/libmypaint",
					"zoi:@main/librsvg",
					"zoi:@main/libwmf",
					"zoi:@main/mypaint-brushes",
					"zoi:@main/openexr",
					"zoi:@main/pango",
					"zoi:@main/poppler-data",
					"zoi:@main/poppler:glib",
					"zoi:@main/python/pycairo",
					"zoi:@main/python/pygobject",
				},
				optional = {
					"zoi:@core/alsa/lib:MIDI event controller module",
					"zoi:@core/bash-completion:bash completion",
					"zoi:@main/cfitsio:FITS support",
					"zoi:@main/ghostscript:PostScript support",
					"zoi:@main/gnome/gjs:JavaScript scripting support",
					"zoi:@main/gnome/gvfs:HTTP/S and other remote locations",
					"zoi:@main/gutenprint:printing with Gutenprint's drivers",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/babl:dev",
					"zoi:@main/cairo:dev",
					"zoi:@main/gdk-pixbuf2:dev",
					"zoi:@main/gegl:dev",
					-- gimp-3.0.pc requires it, and libgimp's headers include it.
					"zoi:@main/gexiv2:dev",
					"zoi:@main/gimp",
					"zoi:@main/gnome/gtk3:dev",
					"zoi:@main/pango:dev",
				},
			},
			docs = {},
		},
	},
	test = {
		required = {
			"zoi:@main/xorg/xvfb",
		},
	},
})

local src = "gimp-" .. version
local dev_files = {
	"usr/bin/gimptool*",
	"usr/include",
	"usr/lib/libgimp*.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
	"usr/share/man/man1/gimptool*",
	"usr/share/vala",
}
local doc_files = { "usr/share/doc" }

function prepare()
	once.run("prepared", function()
		-- GIMP 3.2.8 looks only for gexiv2 0.14, @main/gexiv2 is 0.16 (Arch
		-- Linux builds GIMP with its older libgexiv2). 0001: upstream's
		-- merge request for it; 0002: the introspection data it leaves out.
		sh.run(
			[[
			for p in "$PKGLUADIR"/patches/*.patch; do
				patch -d "$SRC" -Np1 -i "$p"
			done
		]],
			{ SRC = src }
		)
		-- As Arch Linux: the AppStream validation of the desktop metadata
		-- (appstreamcli reaching the network) is cut.
		sh.run([[sed -i '/appstreamcli.found/,$d' "$SRC/desktop/meson.build"]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Dopenmp=enabled",
			"-Dcheck-update=no",
			"-Dopenexr=enabled",
			"-Dheadless-tests=disabled",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.remove(dev_files)
		files.remove(doc_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "docs" then
		files.keep(doc_files)
	end

	zlicense(src .. "/COPYING")
	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (Arch Linux's check()); then the staged console
		-- GIMP runs a Python 3 batch script through the PDB: a new image is
		-- filled, blurred with a GEGL filter and exported as PNG and
		-- OpenEXR, and the plug-ins of the optional formats are present.
		main = [==[
			meson test -C build --print-errorlogs
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			export GI_TYPELIB_PATH="$ROOT/usr/lib/girepository-1.0"
			export HOME="$(mktemp -d)" XDG_CONFIG_HOME="" XDG_CACHE_HOME=""
			export GIMP3_PLUGINDIR="$ROOT/usr/lib/gimp/3.0"
			export GIMP3_DATADIR="$ROOT/usr/share/gimp/3.0"
			export GIMP3_SYSCONFDIR="$ROOT/etc/gimp/3.0"
			p="$ROOT/usr/lib/gimp/3.0/plug-ins"
			for plug in file-heif file-jpegxl file-jp2 file-webp file-mng file-qoi file-wmf file-fits \
				file-ps file-pdf-load file-svg file-exr file-aa python-console; do
				test -d "$p/$plug"
			done
			cat > batch.py <<'PY'
from gi.repository import Gimp, Gio, GLib
image = Gimp.Image.new(64, 64, Gimp.ImageBaseType.RGB)
layer = Gimp.Layer.new(image, "zoi", 64, 64, Gimp.ImageType.RGB_IMAGE, 100, Gimp.LayerMode.NORMAL)
image.insert_layer(layer, None, 0)
layer.fill(Gimp.FillType.WHITE)
f = Gimp.DrawableFilter.new(layer, "gegl:gaussian-blur", "")
layer.merge_filter(f)
for name in ("zoi.png", "zoi.exr"):
    Gimp.file_save(Gimp.RunMode.NONINTERACTIVE, image, Gio.File.new_for_path(name), None)
image.delete()
PY
			"$ROOT/usr/bin/gimp-console-3.2" -i --no-data --no-fonts --quit \
				--batch-interpreter=python-fu-eval -b - < batch.py
			head -c 8 zoi.png | grep -q PNG
			test -s zoi.exr
		]==],
		dev = [[
			test -f "$ROOT/usr/include/gimp-3.0/libgimp/gimp.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion gimp-3.0)" = "$VER"
			test -s "$ROOT/usr/share/gir-1.0/Gimp-3.0.gir"
			ls "$ROOT"/usr/share/vala/vapi/gimp-3*.vapi >/dev/null
		]],
		docs = [[
			test -s "$ROOT/usr/share/doc/gimp-3.0/libgimp-3.0/index.html"
			test -s "$ROOT/usr/share/doc/gimp-3.0/libgimpui-3.0/index.html"
		]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end

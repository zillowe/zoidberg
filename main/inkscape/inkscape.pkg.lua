local version = ZOI.VERSION or "1.4.4"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The release tarball (media.inkscape.org; it carries the extensions,
-- themes and libcroco submodules); the hash matches Fedora's sources file
-- (sha512). Inkscape signs its tarballs with Marc Jeanmougin's key, a
-- DSA-1024 key that Zoi rejects, so the tarball is pinned by that hash.
-- patches/ holds Fedora's build fix for Poppler 26.06 to 26.08 (from
-- inkscape-1.4.4-poppler-26.08.0.patch in Fedora's inkscape package; Arch
-- Linux carries the same changes as three patches).
local sha512 =
	"6ccaad4c63f8f654529a801dfe649501afd8b1243094e0222afbf8141258ab139f418efc112c0a2061a1bba7230ae13a0fc9fdc55ce9052630607a94500c9edd"
local tarball = "inkscape-" .. version .. ".tar.xz"

-- Inkscape, the SVG vector graphics editor, as Arch Linux builds it (with
-- CMake's defaults): GTK 3 through gtkmm-3.0, lib2geom (the system copy),
-- PDF import with Poppler (and its cairo backend), CorelDRAW, Visio and
-- WordPerfect Graphics import (libcdr, libvisio, libwpg), GraphicsMagick
-- for raster extensions (ImageMagick 7 is not supported; Fedora builds the
-- same way), spell checking (gspell), the XML editor's syntax colouring
-- (GtkSourceView 4), Potrace's Trace Bitmap, OpenMP, Little CMS, readline
-- shell mode, D-Bus, X11 and the bundled extensions with the Python modules
-- they import (inkex on lxml, numpy, tinycss2, cssselect, Pillow, scour,
-- PyGObject; the extension manager's requests, CacheControl, filelock,
-- msgpack, zstandard, appdirs, Beautiful Soup and chardet).
-- Its own libraries (libinkscape_base) stay private in /usr/lib/inkscape.
-- Arch Linux runs no tests; test() exports with the staged program and
-- runs a Python extension.
-- Left optional, as in Arch Linux: gvfs (clip art import over the
-- network), fig2dev (XFig import), pstoedit and TeX Live (LaTeX formulas):
-- the first is GNOME's virtual file system, the others are not packaged.

metadata({
	name = "inkscape",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Professional vector graphics editor",
	website = "https://inkscape.org/",
	git = "https://gitlab.com/inkscape/inkscape",
	license = "GPL-2.0-or-later AND GPL-3.0-or-later AND LGPL-2.1-or-later AND CC-BY-SA-3.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Inkscape developers",
		website = "https://inkscape.org/",
	},
	bins = { "inkscape", "inkview" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	ci = {
		-- A large C++ build (hundreds of translation units with gtkmm and
		-- lib2geom templates): the largest runner, with a longer timeout.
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
	compat = {
		hints = { dnf = "inkscape", pacman = "inkscape", apt = "inkscape" },
	},
	tags = { "graphics", "vector", "svg", "editor", "gui", "gtk" },
	sources = {
		{
			url = {
				"https://media.inkscape.org/dl/resources/file/" .. tarball,
				"https://src.fedoraproject.org/repo/pkgs/inkscape/"
					.. tarball
					.. "/sha512/"
					.. sha512
					.. "/"
					.. tarball,
			},
			sha512 = sha512,
		},
		{ path = "patches/inkscape-1.4.4-poppler-26.08.0.patch" },
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cmake",
					"zoi:@core/fontconfig",
					"zoi:@core/freetype2",
					"zoi:@core/gc",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/harfbuzz",
					"zoi:@core/lcms2:dev",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libpng",
					"zoi:@core/libxml2",
					"zoi:@core/libxslt",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					-- pod2man
					"zoi:@core/perl",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/readline",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/zlib",
					"zoi:@main/boost:dev",
					"zoi:@main/cairo:dev",
					"zoi:@main/double-conversion:dev",
					"zoi:@main/gdk-pixbuf2:dev",
					"zoi:@main/gnome/gspell:dev",
					"zoi:@main/gnome/gtk3:dev",
					"zoi:@main/gnome/gtkmm-3.0:dev",
					"zoi:@main/gnome/gtksourceview4:dev",
					"zoi:@main/graphicsmagick:dev",
					"zoi:@main/gsl:dev",
					"zoi:@main/lib2geom:dev",
					"zoi:@main/libcdr:dev",
					"zoi:@main/libepoxy",
					"zoi:@main/librevenge:dev",
					"zoi:@main/libvisio:dev",
					"zoi:@main/libwpg:dev",
					"zoi:@main/pango:dev",
					"zoi:@main/poppler:dev",
					"zoi:@main/poppler:glib",
					"zoi:@main/potrace:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/fontconfig",
			"zoi:@core/freetype2",
			"zoi:@core/gc",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libgomp",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/gobject-introspection:runtime",
			"zoi:@core/harfbuzz",
			"zoi:@core/hicolor-icon-theme",
			"zoi:@core/lcms2",
			"zoi:@core/libjpeg-turbo",
			"zoi:@core/libpng",
			"zoi:@core/libxml2",
			"zoi:@core/libxslt",
			"zoi:@core/python",
			"zoi:@core/python/certifi",
			"zoi:@core/python/idna",
			"zoi:@core/python/lxml",
			"zoi:@core/python/packaging",
			"zoi:@core/python/pyserial",
			"zoi:@core/python/requests",
			"zoi:@core/python/urllib3",
			"zoi:@core/readline",
			"zoi:@core/xorg/libx11",
			"zoi:@core/zlib",
			"zoi:@main/boost",
			"zoi:@main/cairo",
			"zoi:@main/double-conversion",
			"zoi:@main/fonts/ttf-dejavu",
			"zoi:@main/gdk-pixbuf2",
			"zoi:@main/gnome/atkmm-1.6",
			"zoi:@main/gnome/cairomm-1.0",
			"zoi:@main/gnome/glibmm-2.4",
			"zoi:@main/gnome/gspell",
			"zoi:@main/gnome/gtk3",
			"zoi:@main/gnome/gtkmm-3.0",
			"zoi:@main/gnome/gtksourceview4",
			"zoi:@main/gnome/libsigc-2.0",
			"zoi:@main/gnome/pangomm-1.4",
			"zoi:@main/graphicsmagick",
			"zoi:@main/gsl",
			"zoi:@main/lib2geom",
			"zoi:@main/libcdr",
			"zoi:@main/libepoxy",
			"zoi:@main/librevenge",
			"zoi:@main/libvisio",
			"zoi:@main/libwpg",
			"zoi:@main/pango",
			"zoi:@main/poppler",
			"zoi:@main/poppler:glib",
			"zoi:@main/potrace",
			"zoi:@main/python/appdirs",
			"zoi:@main/python/beautifulsoup4",
			"zoi:@main/python/cachecontrol",
			"zoi:@main/python/chardet",
			"zoi:@main/python/cssselect",
			"zoi:@main/python/filelock",
			"zoi:@main/python/msgpack",
			"zoi:@main/python/numpy",
			"zoi:@main/python/pillow",
			"zoi:@main/python/pycairo",
			"zoi:@main/python/pygobject",
			"zoi:@main/python/scour",
			"zoi:@main/python/tinycss2",
			"zoi:@main/python/zstandard",
		},
		optional = {
			"zoi:@main/gnome/gvfs:import clip art over the network",
		},
	},
	test = {
		required = {
			"zoi:@core/python/certifi",
			"zoi:@core/python/idna",
			"zoi:@core/python/lxml",
			"zoi:@core/python/packaging",
			"zoi:@core/python/pyserial",
			"zoi:@core/python/requests",
			"zoi:@core/python/urllib3",
			"zoi:@main/python/appdirs",
			"zoi:@main/python/beautifulsoup4",
			"zoi:@main/python/cachecontrol",
			"zoi:@main/python/chardet",
			"zoi:@main/python/cssselect",
			"zoi:@main/python/filelock",
			"zoi:@main/python/msgpack",
			"zoi:@main/python/numpy",
			"zoi:@main/python/pillow",
			"zoi:@main/python/pycairo",
			"zoi:@main/python/pygobject",
			"zoi:@main/python/scour",
			"zoi:@main/python/tinycss2",
			"zoi:@main/python/zstandard",
			"zoi:@main/xorg/xvfb",
		},
	},
})

-- The tarball's top directory carries the release date and commit (as the
-- name of its signature, inkscape-1.4.4_2026-05-05_dcaf3e7d9e.tar.xz.sig).
local src = "inkscape-" .. version .. "_2026-05-05_dcaf3e7d9e"

function prepare()
	once.run("prepared", function()
		sh.run(
			[[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/inkscape-1.4.4-poppler-26.08.0.patch"]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DWITH_IMAGE_MAGICK=OFF",
			"-DWITH_GRAPHICS_MAGICK=ON",
			"-DWITH_INTERNAL_2GEOM=OFF",
			"-DBUILD_TESTING=OFF",
			-- Only login shells have it on PATH; without it the manual
			-- pages are left out.
			"-DPOD2MAN=/usr/bin/core_perl/pod2man",
			"-Wno-dev",
		})
		cmake.build("build")
	end)
end

function package()
	cmake.install("build")
	zlicense(src .. "/COPYING")
end

function test()
	-- The staged program (on Xvfb, as the export path initializes GTK):
	-- its version, an SVG exported to PNG and PDF, a PDF imported back
	-- through Poppler, and a Python extension run (Optimized SVG, through
	-- scour) with the bundled inkex.
	sh.run(
		[=[
		export LD_LIBRARY_PATH="$ROOT/usr/lib/inkscape"
		export INKSCAPE_DATADIR="$ROOT/usr/share"
		export PYTHONPATH="$ROOT/usr/share/inkscape/extensions"
		export HOME="$(mktemp -d)"
		ink="$ROOT/usr/bin/inkscape"
		"$ink" --version | grep -q "Inkscape $VER"
		cat > zoi.svg <<'EOF'
<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64"><rect id="r" x="8" y="8" width="48" height="48" fill="#ff0000"/><text x="10" y="40" font-family="DejaVu Sans">Zoi</text></svg>
EOF
		xvfb-run -a -s '-nolisten local' "$ink" --export-type=png --export-filename=zoi.png zoi.svg
		xvfb-run -a -s '-nolisten local' "$ink" --export-type=pdf --export-filename=zoi.pdf zoi.svg
		head -c 8 zoi.png | grep -q PNG
		head -c 5 zoi.pdf | grep -q '%PDF'
		xvfb-run -a -s '-nolisten local' "$ink" --pdf-poppler --export-type=svg --export-filename=back.svg zoi.pdf
		grep -q '<svg' back.svg
		xvfb-run -a -s '-nolisten local' "$ink" --export-type=svg --export-extension=org.inkscape.output.scour_inkscape \
			--export-filename=opt.svg zoi.svg
		grep -q '<rect' opt.svg
		python3 -c 'import inkex; assert inkex.__version__'
		test -f "$ROOT/usr/share/applications/org.inkscape.Inkscape.desktop"
	]=],
		{ VER = version }
	)
	return true
end

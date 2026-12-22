local version = ZOI.VERSION or "13.0.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- The PyPI sdist; the hash is PyPI's published sha256 (its JSON API).
-- PyPI sdists are not PGP-signed (Arch Linux builds the git tag).
local sha256 = "cdcd1ba258178f7356d74170c9a81ba4eab6a5d55748bc402a5a2a6fe6be3510"

-- Pillow, the Python imaging library (the PIL fork), as Arch Linux's
-- python-pillow, with every codec and feature Arch builds: JPEG
-- (libjpeg-turbo), JPEG 2000 (OpenJPEG), TIFF, WebP, AVIF, zlib/PNG,
-- FreeType with complex text layout (libraqm), Little CMS colour
-- management, libimagequant quantization, XCB screen grabs and the Tk
-- bridge (ImageTk, when tkinter is installed). Inkscape's extensions
-- (raster import/export, the image tools) use it. test() runs upstream's
-- self test and checks each feature is compiled in.

metadata({
	name = "pillow",
	repo = "main/python",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Python Imaging Library (Fork)",
	website = "https://python-pillow.github.io/",
	git = "https://github.com/python-pillow/Pillow",
	license = "MIT-CMU",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Jeffrey A. Clark and the Pillow contributors",
		website = "https://github.com/python-pillow/Pillow",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	compat = {
		hints = { dnf = "python3-pillow", pacman = "python-pillow", apt = "python3-pil" },
	},
	tags = { "python", "library", "imaging", "graphics" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/p/pillow/pillow-" .. version .. ".tar.gz",
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/freetype2",
					"zoi:@core/gcc",
					"zoi:@core/lcms2:dev",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libtiff:dev",
					"zoi:@core/libwebp:dev",
					"zoi:@core/openjpeg2:dev",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/installer",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
					"zoi:@core/tk",
					"zoi:@core/xorg/libxcb:dev",
					"zoi:@core/zlib",
					"zoi:@main/libavif:dev",
					"zoi:@main/libimagequant:dev",
					"zoi:@main/libraqm:dev",
					"zoi:@main/python/pybind11",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/freetype2",
			"zoi:@core/glibc",
			"zoi:@core/lcms2",
			"zoi:@core/libjpeg-turbo",
			"zoi:@core/libtiff",
			"zoi:@core/libwebp",
			"zoi:@core/openjpeg2",
			"zoi:@core/python",
			"zoi:@core/python/packaging",
			"zoi:@core/xorg/libxcb",
			"zoi:@core/zlib",
			"zoi:@main/libavif",
			"zoi:@main/libimagequant",
			"zoi:@main/libraqm",
		},
		optional = {
			"zoi:@core/tk:ImageTk (with tkinter)",
		},
	},
	-- What the package imports: Zoi installs the test group for test(), not
	-- the runtime one.
	test = {
		required = {
			"zoi:@core/python/packaging",
		},
	},
})

local src = "pillow-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's self test (Arch Linux's check() runs it first), then
	-- every feature Arch builds is compiled in, and an image is drawn,
	-- converted and saved as WebP and AVIF.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		(cd "$SRC" && PYTHONPATH="$site" python3 -P selftest.py)
		PYTHONPATH="$site" python3 -P - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('pillow') == sys.argv[1], version('pillow')
from PIL import Image, ImageDraw, features
for f in ('pil', 'freetype2', 'littlecms2', 'webp', 'avif', 'jpg', 'jpg_2000', 'zlib',
          'libtiff', 'raqm', 'libjpeg_turbo', 'libimagequant', 'xcb'):
    assert features.check(f), f
im = Image.new('RGB', (32, 32), 'white')
ImageDraw.Draw(im).ellipse((4, 4, 28, 28), fill='red')
im.save('zoi.webp')
im.save('zoi.avif')
assert Image.open('zoi.webp').size == (32, 32)
assert Image.open('zoi.avif').format == 'AVIF'
assert im.quantize(4, method=Image.Quantize.LIBIMAGEQUANT).mode == 'P'
PY
	]=],
		{ SRC = src, VER = version }
	)
	return true
end

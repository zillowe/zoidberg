local version = ZOI.VERSION or "2.0.1"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "7a518e6c7b0b36169cc62b5467283ccd02d68537e6572fe6dd37a9ab3f368834dec58f6a25e94ed60fdb6549b26fa454e49ad34738fce2c7d201ae5b4f3e2b63"
-- PyPI sdists are not PGP-signed. The hash matches Gentoo's Manifest.

metadata({
	name = "imagesize",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Get image size from headers (BMP/PNG/JPEG/JPEG2000/GIF/TIFF/SVG/Netpbm/WebP/AVIF/HEIC/HEIF)",
	website = "https://github.com/shibukawa/imagesize_py",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The imagesize developers",
		website = "https://github.com/shibukawa/imagesize_py",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "image" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/i/imagesize/imagesize-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/installer",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
		},
	},
})

local src = "imagesize-" .. version

function build()
	python.build(src, { skip_dependency_check = true })
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE.rst")
end

function test()
	-- The packaged version, and the sizes read from a PNG and a GIF header.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('imagesize') == sys.argv[1], version('imagesize')
import os, struct, tempfile
import imagesize
d = tempfile.mkdtemp()
png = os.path.join(d, "t.png")
open(png, "wb").write(b"\x89PNG\r\n\x1a\n" + struct.pack(">I", 13) + b"IHDR"
    + struct.pack(">IIBBBBB", 3, 2, 8, 2, 0, 0, 0) + b"\0" * 4)
gif = os.path.join(d, "t.gif")
open(gif, "wb").write(b"GIF89a" + struct.pack("<HH", 5, 7) + b"\0" * 16)
assert imagesize.get(png) == (3, 2), imagesize.get(png)
assert imagesize.get(gif) == (5, 7), imagesize.get(gif)
PY
	]=],
		{ VER = version }
	)
	return true
end

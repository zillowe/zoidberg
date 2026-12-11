local version = ZOI.VERSION or "2.0.1"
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

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, TOP = "imagesize-" .. version } }

function build()
	cmd(
		[[
		cd "$TOP"
		python -m build --wheel --no-isolation --skip-dependency-check
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "$TOP"
		python -m installer --destdir="$ROOT" dist/*.whl
	]],
		opts
	)
	zlicense("imagesize-" .. version .. "/LICENSE.rst")
end

function test()
	cmd(
		[[
		ls "$ROOT"/usr/lib/python3*/site-packages/imagesize-"$VER".dist-info/METADATA
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 -c "import imagesize"
	]],
		opts
	)
	return true
end

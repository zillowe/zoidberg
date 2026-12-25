local version = ZOI.VERSION or "0.7.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- PyPI's sdist (not signed); the sha256 is the one PyPI publishes for it.
local sha256 = "67fd890fb09d1e068cfe1b4dc8e204430ae7632102b4a4f854b093b6f02b3950"

-- ml_dtypes: the NumPy dtype extensions used in machine learning
-- (bfloat16, the float8, float6 and float4 formats, int4 and friends), as
-- Arch Linux's python-ml-dtypes builds it with scikit-build-core, but on
-- the system Eigen (@main/eigen): Arch Linux clones Eigen's git master into
-- the submodule; here the sdist's bundled copy is deleted and a
-- Zoidberg patch (patches/) finds the system one. Upstream's tests need
-- absl-py, which is not packaged; test() uses the staged module's types
-- with NumPy. ONNX's Python module (@main/onnx) needs it.

metadata({
	name = "ml-dtypes",
	repo = "main/python",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A stand-alone implementation of several NumPy dtype extensions used in machine learning",
	website = "https://github.com/jax-ml/ml_dtypes",
	git = "https://github.com/jax-ml/ml_dtypes",
	-- The extension instantiates Eigen's (MPL-2.0) templates.
	license = "Apache-2.0 AND MPL-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The ml_dtypes authors",
		website = "https://github.com/jax-ml/ml_dtypes",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-ml-dtypes", pacman = "python-ml-dtypes", apt = "python3-ml-dtypes" },
	},
	tags = { "python", "library", "numpy", "machine-learning" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/m/ml_dtypes/ml_dtypes-" .. version .. ".tar.gz",
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cmake",
					"zoi:@core/gcc",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/installer",
					"zoi:@main/eigen",
					"zoi:@main/python/numpy",
					"zoi:@main/python/scikit-build-core",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/python",
			"zoi:@main/python/numpy",
		},
	},
})

local src = "ml_dtypes-" .. version

function prepare()
	sh.run(
		[[
		rm -r "$SRC/third_party/eigen"
		patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/0001-use-system-eigen.patch"
	]],
		{ SRC = src }
	)
end

function build()
	-- numpy~=2.0 in build-system.requires pins an older NumPy than the one
	-- packaged; the extension builds against any NumPy 2.
	python.build(src, { skip_dependency_check = true })
end

function package()
	python.install(src)
	zdoc(src .. "/README.md")
	zlicense(src .. "/LICENSE")
	zlicense(src .. "/LICENSE.eigen")
end

function test()
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
import numpy as np
import ml_dtypes
from ml_dtypes import bfloat16, float8_e4m3fn, int4
assert ml_dtypes.__version__ == sys.argv[1], ml_dtypes.__version__
a = np.array([1.0, 2.5, -3.0], dtype=bfloat16)
assert a.dtype == bfloat16 and float(a.sum()) == 0.5
assert np.array([448.0], dtype=np.float32).astype(float8_e4m3fn).astype(np.float32)[0] == 448.0
assert ml_dtypes.finfo(bfloat16).bits == 16
assert int(np.array([7], dtype=int4)[0]) == 7
PY
	]=],
		{ VER = version }
	)
	return true
end

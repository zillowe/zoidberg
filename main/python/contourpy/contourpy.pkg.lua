local version = ZOI.VERSION or "1.4.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- Upstream's sdist from PyPI; the hash is PyPI's published sha256.
local sha256 = "20156f5a1ac4f8ce02656e39a61e82164a3d359796dc8026f75b062783d500e1"

-- contourpy, contours of two-dimensional grids, as Arch Linux's
-- python-contourpy. Matplotlib uses it.

metadata({
	name = "contourpy",
	repo = "main/python",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Contours of 2D quadrilateral grids",
	website = "https://contourpy.readthedocs.io/",
	git = "https://github.com/contourpy/contourpy",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Ian Thomas and the contourpy contributors",
		website = "https://contourpy.readthedocs.io/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	compat = {
		hints = { dnf = "python3-contourpy", pacman = "python-contourpy", apt = "python3-contourpy" },
	},
	tags = { "python", "c++", "library" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/c/contourpy/contourpy-" .. version .. ".tar.gz",
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/gzip",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/installer",
					"zoi:@core/python/meson-python",
					"zoi:@core/tar",
					"zoi:@main/python/pybind11",
				},
			},
		},
	},
	-- What the test imports: Zoi installs the test group for test(), not the
	-- runtime one.
	test = {
		required = {
			"zoi:@main/python/numpy",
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

local src = "contourpy-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)

	zlicense(src .. "/LICENSE")
end

function test()
	-- The staged module finds the one contour of a slope.
	sh.run(
		[[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - <<'PY'
import contourpy
lines = contourpy.contour_generator(z=[(0, 1), (0, 1)]).lines(0.5)
assert len(lines) == 1
assert sorted(map(tuple, lines[0].tolist())) == [(0.5, 0), (0.5, 1)], lines
PY
	]],
		{ SRC = src }
	)
	return true
end

local version = ZOI.VERSION or "3.11.2"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- Upstream's sdist from PyPI; the hash is PyPI's published sha256.
local sha256 = "cec596316640f2b394b8f0daa0ea61a8eae82d017b620b9f202befb972a59ea4"

-- Matplotlib, the Python plotting library, as Arch Linux's
-- python-matplotlib: with the system's FreeType and Qhull, and also its
-- libraqm (upstream would download copies of all three), without the tests.
-- FreeCAD's plots use it. Windows need a GUI toolkit: PySide, or Tk.

metadata({
	name = "matplotlib",
	repo = "main/python",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	ci = {
		tags = {
			["linux-amd64"] = "saas-linux-large-amd64",
			linux = "saas-linux-large-amd64",
		},
	},
	description = "Plotting library for Python",
	website = "https://matplotlib.org/",
	git = "https://github.com/matplotlib/matplotlib",
	license = "PSF-2.0 AND BSD-3-Clause AND MIT AND OFL-1.1 AND Bitstream-Vera",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "John D. Hunter and the Matplotlib development team",
		website = "https://matplotlib.org/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	compat = {
		hints = { dnf = "python3-matplotlib", pacman = "python-matplotlib", apt = "python3-matplotlib" },
	},
	tags = { "python", "c++", "library", "plotting", "science" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/m/matplotlib/matplotlib-" .. version .. ".tar.gz",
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
					"zoi:@core/gzip",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/installer",
					"zoi:@core/python/meson-python",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/setuptools-scm",
					"zoi:@core/sed",
					"zoi:@core/tar",
					"zoi:@main/libraqm:dev",
					"zoi:@main/python/numpy",
					"zoi:@main/python/pybind11",
					"zoi:@main/qhull:dev",
				},
			},
		},
	},
	-- What the test imports: Zoi installs the test group for test(), not the
	-- runtime one.
	test = {
		required = {
			"zoi:@core/python/packaging",
			"zoi:@main/python/contourpy",
			"zoi:@main/python/cycler",
			"zoi:@main/python/fonttools",
			"zoi:@main/python/kiwisolver",
			"zoi:@main/python/numpy",
			"zoi:@main/python/pillow",
			"zoi:@main/python/pyparsing",
			"zoi:@main/python/python-dateutil",
		},
	},
	runtime = {
		required = {
			"zoi:@core/freetype2",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/python",
			"zoi:@core/python/packaging",
			"zoi:@main/libraqm",
			"zoi:@main/python/contourpy",
			"zoi:@main/python/cycler",
			"zoi:@main/python/fonttools",
			"zoi:@main/python/kiwisolver",
			"zoi:@main/python/numpy",
			"zoi:@main/python/pillow",
			"zoi:@main/python/pyparsing",
			"zoi:@main/python/python-dateutil",
			"zoi:@main/qhull",
		},
		optional = {
			"zoi:@core/tk: the Tk windows",
			"zoi:@main/kde/pyside6: the Qt windows",
		},
	},
})

local src = "matplotlib-" .. version

function prepare()
	-- As Arch Linux: the pin only concerns editable installs.
	sh.run([[sed -i 's/"setuptools_scm>=7,<10"/"setuptools_scm>=7"/' "$SRC/pyproject.toml"]], { SRC = src })
end

function build()
	sh.run([[
		cd "$SRC"
		python -m build --wheel --no-isolation \
			-Csetup-args=-Dsystem-freetype=true \
			-Csetup-args=-Dsystem-libraqm=true \
			-Csetup-args=-Dsystem-qhull=true
	]], { SRC = src })
end

function package()
	python.install(src)
	sh.run([[
		rm -rf "$ROOT"/usr/lib/python3*/site-packages/matplotlib/tests \
			"$ROOT"/usr/lib/python3*/site-packages/mpl_toolkits/*/tests
		install -Dm644 "$SRC"/LICENSE/* -t "$ROOT/usr/share/licenses/matplotlib"
	]], { SRC = src })

end

function test()
	-- The staged module draws a plot in three formats and triangulates.
	sh.run(
		[[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		export MPLCONFIGDIR="$(mktemp -d)"
		PYTHONPATH="$site" MPLBACKEND=agg python3 - "$MPLCONFIGDIR/plot" <<'PY'
import sys
import matplotlib.pyplot as plt
figure, axes = plt.subplots()
axes.plot([1, 3, 2], label="line")
axes.set_title("$x^2$")
axes.legend()
for kind, magic in ("png", b"\x89PNG"), ("pdf", b"%PDF"), ("svg", b"<?xml"):
    name = sys.argv[1] + "." + kind
    figure.savefig(name)
    assert open(name, "rb").read().startswith(magic)
import matplotlib.tri
assert len(matplotlib.tri.Triangulation([0, 1, 0], [0, 0, 1]).triangles) == 1
PY
		rm -r "$MPLCONFIGDIR"
		readelf -d "$site"/matplotlib/_qhull*.so | grep -q 'NEEDED.*libqhull_r\.so'
		readelf -d "$site"/matplotlib/ft2font*.so | grep -q 'NEEDED.*libfreetype\.so'
	]],
		{ SRC = src }
	)
	return true
end

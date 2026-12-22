local version = ZOI.VERSION or "0.22.1"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- PyPI sdists are not PGP-signed. The hash matches Fedora's
-- python-meson-python sources (sha512).
local sha512 =
	"2ea216661b614d6ac22afec5f432335e0a08a9041df9e479bbb0c381e75631cb58b9a054e8c82d2493b01cd651d1f593392fa53c295ffc5b7cc4a7a534e1a7e3"

-- As Arch Linux's meson-python: a wheel built (by its own backend, which
-- the sdist names with backend-path) and installed with installer.
-- Upstream's test suite builds wheels with pip and git checkouts, so
-- test() builds and installs a small extension module instead.
-- @core/vapoursynth is built with it.

metadata({
	name = "meson-python",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Meson PEP 517 Python build backend",
	website = "https://mesonbuild.com/meson-python/",
	git = "https://github.com/mesonbuild/meson-python",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The meson-python developers",
		website = "https://github.com/mesonbuild/meson-python",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-meson-python", pacman = "meson-python", apt = "python3-mesonpy" },
	},
	tags = { "python", "library", "packaging", "build-system" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/m/meson-python/meson_python-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gzip",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					-- its wheel asks for patchelf where there is none
					"zoi:@core/patchelf",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/installer",
					"zoi:@core/python/packaging",
					"zoi:@core/python/pyproject-metadata",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/meson",
			"zoi:@core/ninja",
			-- RPATHs of the wheels' extension modules
			"zoi:@core/patchelf",
			"zoi:@core/python",
			"zoi:@core/python/packaging",
			"zoi:@core/python/pyproject-metadata",
		},
	},
	test = {
		required = {
			"zoi:@core/gcc",
			"zoi:@core/python/build",
			"zoi:@core/python/installer",
		},
	},
})

local src = "meson_python-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSES/MIT.txt")
end

function test()
	-- The packaged version; then a project with a C extension module is
	-- built into a wheel by the staged backend, installed and imported.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		export PYTHONPATH="$site"
		python3 -c 'import sys; from importlib.metadata import version; assert version("meson-python") == sys.argv[1]' "$VER"
		w="$(mktemp -d "$PWD/meson-python-test.XXXXXX")"
		mkdir "$w/proj"
		cd "$w/proj"
		cat > pyproject.toml <<'EOF'
[build-system]
build-backend = "mesonpy"
requires = ["meson-python"]

[project]
name = "zoitest"
version = "1.0"
EOF
		cat > meson.build <<'EOF'
project('zoitest', 'c')
py = import('python').find_installation()
py.extension_module('zoitest', 'zoitest.c', install: true)
EOF
		cat > zoitest.c <<'EOF'
#include <Python.h>
static PyObject *answer(PyObject *self, PyObject *args) { return PyLong_FromLong(42); }
static PyMethodDef methods[] = { { "answer", answer, METH_NOARGS, NULL }, { NULL } };
static struct PyModuleDef mod = { PyModuleDef_HEAD_INIT, "zoitest", NULL, -1, methods };
PyMODINIT_FUNC PyInit_zoitest(void) { return PyModule_Create(&mod); }
EOF
		python3 -m build --wheel --no-isolation --outdir "$w/dist" .
		python3 -m installer --destdir="$w/inst" "$w"/dist/zoitest-1.0-*.whl
		isite="$(find "$w/inst" -type d -name site-packages)"
		test "$(PYTHONPATH="$isite" python3 -c 'import zoitest; print(zoitest.answer())')" = 42
		cd - >/dev/null
		rm -rf "$w"
	]=],
		{ VER = version }
	)
	return true
end

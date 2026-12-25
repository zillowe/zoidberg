local version = ZOI.VERSION or "1.2.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- PyPI sdists are not PGP-signed. The hash is the sha256 PyPI publishes for
-- the sdist (its JSON API); Arch Linux (1.1.1, b2sum only) and Alpine Linux
-- (1.0.3) are behind. The sdist carries the version file hatch-vcs would
-- read from git.
local sha256 = "03ee1bc2e82c238fa175a805444f9d1587e0e36fd55243b14486c970d8601826"

-- As Arch Linux's python-scikit-build-core: a wheel built with hatchling
-- and hatch-vcs, installed with installer; CMake and Ninja at run time.
-- Upstream's tests need cattrs, pytest-subprocess, validate-pyproject and
-- virtualenv (not packaged) and pip downloads, so test() builds a small
-- CMake extension into a wheel with the staged backend instead.

metadata({
	name = "scikit-build-core",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "Python build backend for CMake projects",
	website = "https://scikit-build-core.readthedocs.io/",
	git = "https://github.com/scikit-build/scikit-build-core",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Henry Schreiner and the scikit-build team",
		website = "https://scikit-build.org/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = {
			dnf = "python3-scikit-build-core",
			pacman = "python-scikit-build-core",
			apt = "python3-scikit-build-core",
		},
	},
	tags = { "python", "library", "build-system", "cmake" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/s/scikit-build-core/scikit_build_core-"
				.. version
				.. ".tar.gz",
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gzip",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/hatch-vcs",
					"zoi:@core/python/hatchling",
					"zoi:@core/python/installer",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/cmake",
			"zoi:@core/ninja",
			"zoi:@core/python",
			"zoi:@core/python/packaging",
			"zoi:@core/python/pathspec",
		},
	},
	-- What the backend uses: Zoi installs the test group for test(), not the
	-- runtime one.
	test = {
		required = {
			"zoi:@core/cmake",
			"zoi:@core/ninja",
			"zoi:@core/python/packaging",
			"zoi:@core/python/pathspec",
			"zoi:@core/gcc",
			"zoi:@core/python/build",
		},
	},
})

local src = "scikit_build_core-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- A C extension built into a wheel by the staged backend (CMake and
	-- Ninja), then imported.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 -c "import scikit_build_core; assert scikit_build_core.__version__ == '$VER'"
		t="$(mktemp -d)"
		cat > "$t/pyproject.toml" <<'EOF'
[build-system]
requires = ["scikit-build-core"]
build-backend = "scikit_build_core.build"
[project]
name = "zoiprobe"
version = "1.0"
EOF
		cat > "$t/CMakeLists.txt" <<'EOF'
cmake_minimum_required(VERSION 3.15)
project(zoiprobe LANGUAGES C)
find_package(Python COMPONENTS Interpreter Development.Module REQUIRED)
Python_add_library(zoiprobe MODULE zoiprobe.c WITH_SOABI)
install(TARGETS zoiprobe DESTINATION .)
EOF
		cat > "$t/zoiprobe.c" <<'EOF'
#include <Python.h>
static struct PyModuleDef m = { PyModuleDef_HEAD_INIT, "zoiprobe", NULL, -1, NULL };
PyMODINIT_FUNC PyInit_zoiprobe(void) { PyObject *o = PyModule_Create(&m); PyModule_AddIntConstant(o, "answer", 42); return o; }
EOF
		(cd "$t" && PYTHONPATH="$site" python3 -m build --wheel --no-isolation)
		python3 -m installer --destdir="$t/inst" "$t"/dist/*.whl
		isite="$(find "$t/inst" -type d -name site-packages)"
		PYTHONPATH="$isite" python3 -c "import zoiprobe; assert zoiprobe.answer == 42"
		rm -r "$t"
	]=],
		{ VER = version }
	)
	return true
end

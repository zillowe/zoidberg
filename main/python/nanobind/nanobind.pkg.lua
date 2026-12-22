local version = ZOI.VERSION or "3.1.0"
local sh = REQUIRE("sh")
-- GitHub's archive of the v3.1.0 tag (without the robin-map submodule);
-- the hash matches Alpine Linux's APKBUILD (sha512sums). Upstream signs
-- nothing.
local sha512 =
	"3cbf96c73323dc71bc6fc463e087857493c7711ffcb2a8f4fe2a479bd3f0268d0b3c4bab7138d87e98475ec34a5f51be273d5522cb1ec63d90a1a83badd90a75"

-- nanobind, the small and fast C++/Python binding library (pybind11's
-- successor by the same author), as Arch Linux's nanobind: the Python
-- package (its headers, sources and CMake package) built into a wheel with
-- scikit-build-core and installed with installer, on the system robin-map
-- (@main/robin-map, NB_USE_SUBMODULE_DEPS=OFF, as Arch and Alpine Linux)
-- instead of the git submodule, with the headers and CMake package linked
-- into /usr/include and /usr/lib/cmake. Upstream's test suite needs
-- PyTorch, TensorFlow and SciPy (Arch Linux ignores its failures), so it
-- is not built; test() builds and imports an extension module through the
-- staged CMake package. ONNX's Python module (@main/onnx) is built with it.

metadata({
	name = "nanobind",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "Tiny and efficient C++/Python bindings",
	website = "https://nanobind.readthedocs.io/",
	git = "https://github.com/wjakob/nanobind",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Wenzel Jakob",
		website = "https://github.com/wjakob",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-nanobind-devel", pacman = "nanobind", apt = "nanobind-dev" },
	},
	tags = { "python", "c++", "library", "bindings" },
	sources = {
		{
			url = "https://github.com/wjakob/nanobind/archive/refs/tags/v" .. version .. "/nanobind-" .. version .. ".tar.gz",
			sha512 = sha512,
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
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/installer",
					"zoi:@main/python/scikit-build-core",
					"zoi:@main/robin-map",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@main/robin-map",
		},
	},
})

local src = "nanobind-" .. version

function build()
	sh.run(
		[[
		cd "$SRC"
		SKBUILD_CMAKE_ARGS="-DCMAKE_BUILD_TYPE=None;-DNB_USE_SUBMODULE_DEPS=OFF" \
			python -m build --wheel --no-isolation
	]],
		{ SRC = src }
	)
end

function package()
	sh.run(
		[[
		cd "$SRC"
		python -m installer --destdir="$ROOT" dist/*.whl
		site="$(python -c 'import site; print(site.getsitepackages()[0])')"
		test ! -e "$ROOT$site/nanobind/ext/robin_map"
		install -dm755 "$ROOT/usr/include" "$ROOT/usr/lib/cmake"
		ln -sr "$ROOT$site/nanobind/include/nanobind" "$ROOT/usr/include/nanobind"
		ln -sr "$ROOT$site/nanobind/cmake" "$ROOT/usr/lib/cmake/nanobind"
	]],
		{ SRC = src }
	)
	zdoc(src .. "/README.md")
	zlicense(src .. "/LICENSE")
end

local module = [==[
#include <nanobind/nanobind.h>
#include <nanobind/stl/string.h>
#include <string>
namespace nb = nanobind;
NB_MODULE(zoiprobe, m) {
	m.def("add", [](int a, int b) { return a + b; });
	m.def("greet", [](const std::string &n) { return "hello " + n; });
}]==]

function test()
	-- The staged package reports its version and CMake directory, and an
	-- extension module built through it (on the system robin-map) imports.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		export PYTHONPATH="$site"
		test "$(python3 -c 'import nanobind; print(nanobind.__version__)')" = "$VER"
		test -f "$ROOT/usr/include/nanobind/nanobind.h"
		test -f "$ROOT/usr/lib/cmake/nanobind/nanobind-config.cmake"
		t="$(mktemp -d)"
		printf '%s\n' "$MODULE" > "$t/m.cpp"
		cat > "$t/CMakeLists.txt" <<'EOF'
cmake_minimum_required(VERSION 3.15)
project(zoiprobe LANGUAGES CXX)
find_package(Python 3.10 COMPONENTS Interpreter Development.Module REQUIRED)
find_package(nanobind CONFIG REQUIRED)
nanobind_add_module(zoiprobe m.cpp)
EOF
		cmake -S "$t" -B "$t/b" -G Ninja -Dnanobind_DIR="$(python3 -m nanobind --cmake_dir)"
		cmake --build "$t/b"
		PYTHONPATH="$t/b" python3 -c "import zoiprobe; assert zoiprobe.add(2, 3) == 5; assert zoiprobe.greet('zoi') == 'hello zoi'"
		rm -r "$t"
	]=],
		{ VER = version, MODULE = module }
	)
	return true
end

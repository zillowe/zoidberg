local version = ZOI.VERSION or "3.1.0"
local cmake = REQUIRE("cmake")
local sh = REQUIRE("sh")
-- GitHub's archive of the v3.1.0 tag; the hash matches Arch Linux's
-- PKGBUILD (sha256). Upstream signs nothing.
local sha256 = "ef712655692a2e9bf7bb7874c022564a45f91d847ddee987e720cd9e28849665"

-- As Arch Linux's pybind11: the Python package built into a wheel with
-- scikit-build-core and installed with installer, with the headers, the
-- CMake package and the pkg-config file linked into /usr/include and
-- /usr/lib, so C++ projects find them without Python. Upstream's test
-- modules are built with CMake and run under pytest, as Arch's check()
-- (Boost, NumPy and the Eigen tests are optional and skip when missing;
-- Eigen and SciPy are not packaged); the embedding tests need Catch2 2,
-- which Arch downloads, so they are left off.

metadata({
	name = "pybind11",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "Seamless operability between C++11 and Python",
	website = "https://pybind11.readthedocs.io/",
	git = "https://github.com/pybind/pybind11",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Wenzel Jakob and the pybind11 contributors",
		website = "https://github.com/pybind/pybind11",
	},
	bins = { "pybind11-config" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "pybind11-config" },
		hints = { dnf = "pybind11-devel", pacman = "pybind11", apt = "pybind11-dev" },
	},
	tags = { "python", "c++", "library", "bindings", "header-only" },
	sources = {
		{
			url = "https://github.com/pybind/pybind11/archive/v" .. version .. "/pybind11-" .. version .. ".tar.gz",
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
					"zoi:@core/gzip",
					"zoi:@core/ninja",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/installer",
					"zoi:@core/tar",
					"zoi:@main/python/scikit-build-core",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
		},
		optional = {
			"zoi:@core/python/setuptools: for pybind11.setup_helpers",
		},
	},
	test = {
		required = {
			"zoi:@core/python/pytest",
			"zoi:@main/boost",
			"zoi:@main/python/numpy",
		},
	},
})

local src = "pybind11-" .. version

function build()
	sh.run([[cd "$SRC" && python -m build --wheel --no-isolation]], { SRC = src })
	-- Upstream's test modules, as Arch Linux builds them.
	cmake.configure(src, "build-tests", {
		"-DDOWNLOAD_CATCH=OFF",
		"-DPYBIND11_TEST=ON",
		"-Wno-dev",
	})
	cmake.build("build-tests")
end

function package()
	sh.run([[
		cd "$SRC"
		python -m installer --destdir="$ROOT" dist/*.whl
		site="$(python -c 'import site; print(site.getsitepackages()[0])')"
		install -dm755 "$ROOT/usr/include" "$ROOT/usr/lib/cmake" "$ROOT/usr/lib/pkgconfig"
		ln -sr "$ROOT$site/pybind11/include/pybind11" "$ROOT/usr/include/pybind11"
		ln -sr "$ROOT$site/pybind11/share/cmake/pybind11" "$ROOT/usr/lib/cmake/pybind11"
		ln -sr "$ROOT$site/pybind11/share/pkgconfig/pybind11.pc" "$ROOT/usr/lib/pkgconfig/pybind11.pc"
	]], { SRC = src })
	zlicense(src .. "/LICENSE")
end

local module = [==[
#include <pybind11/pybind11.h>
int add(int a, int b) { return a + b; }
PYBIND11_MODULE(zoiprobe, m) { m.def("add", &add); }]==]

function test()
	-- Upstream's Python tests against the test modules (Arch Linux's
	-- check()); then a module built with the staged headers through the
	-- staged CMake package.
	sh.run(
		[=[
		cmake --build build-tests --target pytest
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		test "$(PYTHONPATH="$site" python3 -m pybind11 --version)" = "$VER"
		test -f "$ROOT/usr/include/pybind11/pybind11.h"
		pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --exists pybind11
		t="$(mktemp -d)"
		printf '%s\n' "$MODULE" > "$t/m.cpp"
		cat > "$t/CMakeLists.txt" <<'EOF'
cmake_minimum_required(VERSION 3.15)
project(zoiprobe LANGUAGES CXX)
find_package(pybind11 CONFIG REQUIRED)
pybind11_add_module(zoiprobe m.cpp)
EOF
		cmake -S "$t" -B "$t/b" -G Ninja -Dpybind11_DIR="$ROOT/usr/lib/cmake/pybind11"
		cmake --build "$t/b"
		PYTHONPATH="$t/b" python3 -c "import zoiprobe; assert zoiprobe.add(2, 3) == 5"
		rm -r "$t"
	]=],
		{ VER = version, MODULE = module }
	)
	return true
end

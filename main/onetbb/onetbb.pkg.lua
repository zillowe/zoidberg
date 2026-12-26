local version = ZOI.VERSION or "2023.2.0"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the tag; the hash is the sha512 in Arch Linux's
-- PKGBUILD (and Alpine Linux's). Upstream signs nothing.
local sha512 =
	"4a960b9a8011e30887c71ce6bc7be429d57bc0de22435b5d6c3247e6b3d783c0a053adc6fa189a41076c6e913733bab417456a21d98633cc2f33283e1be58c87"

-- oneTBB (oneAPI Threading Building Blocks), as Arch Linux builds it:
-- libtbb, the scalable allocator (tbbmalloc and its malloc proxy), the
-- hwloc-based tbbbind, and the Python module (TBB4PY, SWIG, with its irml
-- library), non-strict (no -Werror), with Arch's two patches (a C test's
-- linkage and upstream's Python test fix; patches/, matching its
-- sha512sums) and upstream's tests, without test_partitioner (Arch skips
-- it: it hangs on build servers). @main/libblake3 parallelises hashing
-- with it.
--   main:   libtbb.so.12, libtbbmalloc(_proxy).so.2, libtbbbind_2_5.so.3
--   dev:    the headers, the .so links, the CMake and pkg-config files
--   python: the tbb Python module and libirml.so.1

metadata({
	name = "onetbb",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "oneAPI Threading Building Blocks, a high-level C++ threading library",
	website = "https://uxlfoundation.github.io/oneTBB/",
	git = "https://github.com/uxlfoundation/oneTBB",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Intel, the UXL Foundation and the oneTBB contributors",
		website = "https://github.com/uxlfoundation/oneTBB",
	},
	sub_packages = { "main", "dev", "python" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		python = {},
	},
	sub_provides = {
		main = { "libtbb.so", "libtbbmalloc.so", "libtbbmalloc_proxy.so", "libtbbbind_2_5.so" },
		dev = {},
		python = { "libirml.so" },
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	-- A large C++ test suite.
	ci = {
		tags = { ["linux-amd64"] = "saas-linux-2xlarge-amd64", linux = "saas-linux-2xlarge-amd64" },
		timeout = "5h",
	},
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libtbb.so.12", "libtbbmalloc.so.2" },
			hints = { dnf = "tbb", pacman = "onetbb", apt = "libtbb12" },
		},
	},
	tags = { "c++", "library", "threading", "parallel" },
	sources = {
		{
			url = "https://github.com/uxlfoundation/oneTBB/archive/v" .. version .. "/onetbb-" .. version .. ".tar.gz",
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
					"zoi:@core/hwloc:dev",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					-- the Python module
					"zoi:@core/python",
					"zoi:@core/python/pip",
					"zoi:@core/python/setuptools",
					"zoi:@core/swig",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/hwloc",
				},
			},
			-- TBB's CMake files name libirml, of the python sub-package
			dev = {
				required = {
					"zoi:@main/onetbb",
					"zoi:@main/onetbb:python",
				},
			},
			python = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/python",
					"zoi:@main/onetbb",
				},
			},
		},
	},
})

local src = "oneTBB-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libtbb.so",
	"usr/lib/libtbbmalloc.so",
	"usr/lib/libtbbmalloc_proxy.so",
	"usr/lib/libtbbbind_2_5.so",
	"usr/lib/libirml.so",
	"usr/lib/cmake",
	"usr/lib/pkgconfig",
}
local python_files = { "usr/lib/python3*", "usr/lib/libirml.so.*" }

function prepare()
	-- Arch Linux's prepare().
	once.run("prepared", function()
		sh.run(
			[[
			patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/010-onetbb-fix-linkage-of-test-malloc-pure-c.patch"
			patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/020-onetbb-fix-python-test.patch"
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		sh.run(
			[[
			cmake -B build -S "$SRC" -G 'Unix Makefiles' \
				-DCMAKE_BUILD_TYPE=None \
				-DCMAKE_INSTALL_PREFIX=/usr \
				-DCMAKE_INSTALL_LIBDIR=lib \
				-DTBB_STRICT=OFF \
				-DTBB4PY_BUILD=ON \
				-DTCM_STRICT=OFF \
				-Wno-author
			cmake --build build -j"$(nproc)"
		]],
			{ SRC = src }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	sh.run([[DESTDIR="$ROOT" cmake --install build]])
	if sub == "main" then
		files.remove(dev_files)
		files.remove(python_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "python" then
		files.keep(python_files)
	end

	zlicense(src .. "/LICENSE.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (Arch Linux's check()), then a parallel sum
		-- through the staged library.
		main = [[
			ctest --test-dir build --output-on-failure --parallel "$(nproc)" -E test_partitioner
			test -e "$ROOT/usr/lib/libtbb.so.12"
			readelf -d "$ROOT"/usr/lib/libtbbbind_2_5.so.3 | grep -q 'libhwloc'
			cat > t.cpp <<'EOF'
#include <oneapi/tbb/parallel_reduce.h>
#include <oneapi/tbb/blocked_range.h>
int main() {
	long s = oneapi::tbb::parallel_reduce(
		oneapi::tbb::blocked_range<long>(1, 100001), 0L,
		[](const oneapi::tbb::blocked_range<long> &r, long acc) {
			for (long i = r.begin(); i != r.end(); ++i)
				acc += i;
			return acc;
		},
		[](long a, long b) { return a + b; });
	return s == 5000050000L ? 0 : 1;
}
EOF
			c++ -std=c++17 t.cpp -o t -I"$SRC/include" -L"$ROOT/usr/lib" -l:libtbb.so.12
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./t
			rm t.cpp t
		]],
		dev = [[
			test -f "$ROOT/usr/include/oneapi/tbb.h"
			test -f "$ROOT/usr/lib/cmake/TBB/TBBConfig.cmake"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" tbb
		]],
		python = [[
			ls "$ROOT"/usr/lib/libirml.so.* >/dev/null
			site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
			ls -d "$site"/tbb* >/dev/null
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src })
	end
	return true
end

local version = ZOI.VERSION or "1.92.0"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Boost's release tarball (boost_1_92_0.tar.bz2); the hash matches Gentoo's
-- Manifest (SHA512; Arch Linux pins the same file by sha256). Boost signs
-- nothing.
local sha512 =
	"408d1d96996e576d74dabfa43b01c94d46c1eff7452015c4c4eb75e89b70502bb29fea0c08b54a64dd24cc14ffe50cf30f423279524f4a820e864f5da9a8331c"
local tarname = "boost_" .. version:gsub("%.", "_")

-- Boost as Arch Linux builds it: b2 (bootstrapped first, and installed as
-- b2 and bjam), every compiled library shared and static, release variant
-- with debug symbols, C++23, ICU for Boost.Locale and Boost.Regex,
-- bzip2/zlib/xz/zstd for Boost.Iostreams, Boost.Python for the system
-- Python, and Boost.MPI with its Python module through Open MPI, with
-- Arch Linux's patch for Boost.MPI's Python bindings under GCC 16
-- (patches/, upstream boostorg/mpi#179, checked against Arch Linux's
-- sha256), and Boost.Python's NumPy extension (@main/python/numpy, which b2
-- builds when it finds NumPy). Boost runs no test suite in Arch
-- Linux's build (b2's tests take hours); test() checks the staged files
-- and compiles a program against the staged headers.
-- Split as Arch Linux splits it (boost-libs and boost), in Zoidberg's names:
--   main: the shared libraries and the boost.mpi Python module
--   dev:  the headers, .so links, static libraries, CMake packages, b2 and
--         its build system, and the BoostBook XSL and DTDs

metadata({
	name = "boost",
	repo = "main",
	version = version,
	revision = "3",
	-- Without LTO: with it the libraries no longer export the inline functions
	-- and templates of their classes.
	build_flags = {
		cflags = { remove = { "-flto=auto", "-ffat-lto-objects" } },
		ldflags = { remove = { "-flto=auto" } },
	},
	debug = { sub_package = true },
	description = "Free peer-reviewed portable C++ source libraries",
	website = "https://www.boost.org/",
	git = "https://github.com/boostorg/boost",
	license = "BSL-1.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Boost contributors",
		website = "https://www.boost.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = { "b2", "bjam" },
	},
	sub_provides = {
		main = {
			"libboost_atomic.so",
			"libboost_charconv.so",
			"libboost_chrono.so",
			"libboost_cobalt.so",
			"libboost_container.so",
			"libboost_context.so",
			"libboost_contract.so",
			"libboost_coroutine.so",
			"libboost_date_time.so",
			"libboost_fiber.so",
			"libboost_filesystem.so",
			"libboost_graph.so",
			"libboost_graph_parallel.so",
			"libboost_iostreams.so",
			"libboost_json.so",
			"libboost_locale.so",
			"libboost_log.so",
			"libboost_log_setup.so",
			"libboost_math_c99.so",
			"libboost_math_c99f.so",
			"libboost_math_c99l.so",
			"libboost_math_tr1.so",
			"libboost_math_tr1f.so",
			"libboost_math_tr1l.so",
			"libboost_mpi.so",
			"libboost_nowide.so",
			"libboost_prg_exec_monitor.so",
			"libboost_process.so",
			"libboost_program_options.so",
			"libboost_random.so",
			"libboost_regex.so",
			"libboost_serialization.so",
			"libboost_stacktrace_addr2line.so",
			"libboost_stacktrace_basic.so",
			"libboost_stacktrace_from_exception.so",
			"libboost_stacktrace_noop.so",
			"libboost_thread.so",
			"libboost_timer.so",
			"libboost_type_erasure.so",
			"libboost_unit_test_framework.so",
			"libboost_url.so",
			"libboost_wave.so",
			"libboost_wserialization.so",
		},
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- A large build: CI's bigger runner, with more time.
	ci = {
		tags = { ["linux-amd64"] = "saas-linux-2xlarge-amd64", linux = "saas-linux-2xlarge-amd64" },
		timeout = "5h",
	},
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			hints = { dnf = "boost", pacman = "boost-libs" },
		},
		dev = {
			files = { "usr/include/boost/version.hpp" },
			hints = { dnf = "boost-devel", pacman = "boost" },
		},
	},
	tags = { "c++", "library", "boost" },
	sources = {
		{
			url = "https://archives.boost.io/release/" .. version .. "/source/" .. tarname .. ".tar.bz2",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bzip2",
					"zoi:@core/gcc",
					"zoi:@core/icu",
					"zoi:@core/openmpi",
					"zoi:@core/openmpi:dev",
					"zoi:@core/patch",
					"zoi:@core/patchelf",
					"zoi:@core/python",
					"zoi:@core/xz",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
					-- Boost.Python's NumPy extension
					"zoi:@main/python/numpy",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/bzip2",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/icu",
					"zoi:@core/xz",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
				},
				optional = {
					"zoi:@core/openmpi: Boost.MPI",
					"zoi:@core/python: Boost.Python and the boost.mpi module",
					"zoi:@main/python/numpy: Boost.Python's NumPy extension",
				},
			},
			dev = {
				required = {
					"zoi:@main/boost",
				},
				optional = {
					"zoi:@core/python: building against Boost.Python",
				},
			},
		},
	},
})

-- Everything b2 installs goes to fakeinstall/ in the build directory first,
-- then each sub-package copies its part, as Arch Linux's package functions.
local fake_env = [[
fake="$PWD/fakeinstall"
pyver="$(python3 -c 'import sys; print("%d.%d" % sys.version_info[:2])')"
]]

function prepare()
	once.run("prepared", function()
		sh.run([[patch -Np1 -d "$SRC/libs/mpi" -i "$PKGLUADIR/patches/boost_1_92_0_python_mpi_gcc_16.patch"]], {
			SRC = tarname,
		})
	end)
end

function build()
	once.run("built", function()
		sh.run(
			fake_env
				.. [[
			(
				cd "$SRC/tools/build"
				./bootstrap.sh --cxxflags="${CXXFLAGS:-} ${LDFLAGS:-}"
				./b2 install --prefix="$fake"
			)
			ln -sf b2 "$fake/bin/bjam"

			cd "$SRC"
			./bootstrap.sh --with-toolset=gcc --with-icu --with-python=python3
			# Boost.MPI through Open MPI's compiler wrapper.
			echo "using mpi ;" >> project-config.jam

			# BoostBook's XSL and DTDs, which quickbook needs.
			install -dm755 "$fake/share/boostbook"
			cp -a tools/boostbook/xsl tools/boostbook/dtd "$fake/share/boostbook/"

			./b2 install \
				variant=release \
				debug-symbols=on \
				threading=multi \
				runtime-link=shared \
				link=shared,static \
				toolset=gcc \
				cxxstd=23 \
				python="$pyver" \
				cflags="${CPPFLAGS:-} ${CFLAGS:-} -fPIC -O3 -ffat-lto-objects" \
				cxxflags="${CPPFLAGS:-} ${CXXFLAGS:-} -fPIC -O3 -ffat-lto-objects" \
				linkflags="${LDFLAGS:-}" \
				--layout=system \
				-j"$(nproc)" \
				--prefix="$fake"
		]],
			{ SRC = tarname }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	if sub == "main" then
		sh.run(fake_env .. [[
			install -d "$ROOT/usr/lib"
			cp -a "$fake"/lib/*.so.* "$ROOT/usr/lib/"
			# The boost.mpi Python module (boostorg/mpi#112), as Arch Linux
			# installs it.
			site="$ROOT/usr/lib/python$pyver/site-packages/boost"
			install -d "$site"
			touch "$site/__init__.py"
			python3 -m compileall -q -o 0 -o 1 -o 2 -s "$ROOT" -p / "$site"
			cp "$fake"/lib/boost-python*/mpi.so "$site/mpi.so"
			# b2 leaves its build directories in the module's run path.
			patchelf --remove-rpath "$site/mpi.so"
		]])
	elseif sub == "dev" then
		sh.run(fake_env .. [[
			install -d "$ROOT/usr/lib"
			cp -a "$fake/lib/cmake" "$ROOT/usr/lib/"
			cp -a "$fake"/lib/*.so "$fake"/lib/*.a "$ROOT/usr/lib/"
			cp -a "$fake/bin" "$fake/include" "$fake/share" "$ROOT/usr/"
			# The version-less names of the Python libraries
			# (boostorg/python#203), as Arch Linux links them.
			v="$(echo "$pyver" | tr -d .)"
			for lib in python numpy mpi_python; do
				if [ -e "$ROOT/usr/lib/libboost_${lib}${v}.so" ]; then
					ln -sf "libboost_${lib}${v}.so" "$ROOT/usr/lib/libboost_${lib}${pyver%%.*}.so"
				fi
			done
		]])
	end

	zlicense(tarname .. "/LICENSE_1_0.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			for lib in filesystem iostreams locale regex thread program_options json url mpi; do
				test -e "$ROOT/usr/lib/libboost_$lib.so.$VER"
			done
			ls "$ROOT"/usr/lib/libboost_python3*.so."$VER" >/dev/null
			ls "$ROOT"/usr/lib/libboost_numpy3*.so."$VER" >/dev/null
			readelf -d "$ROOT/usr/lib/libboost_locale.so.$VER" | grep -q 'libicuuc'
			readelf -d "$ROOT/usr/lib/libboost_iostreams.so.$VER" | grep -q 'libzstd'
			ls "$ROOT"/usr/lib/python3.*/site-packages/boost/mpi.so >/dev/null
			if readelf -d "$ROOT"/usr/lib/python3.*/site-packages/boost/mpi.so "$ROOT"/usr/lib/*.so.* | grep -E 'R(UN)?PATH.*zoi-build'; then exit 1; fi
			test ! -e "$ROOT/usr/lib/libboost_filesystem.so"
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			grep -q "BOOST_LIB_VERSION \"$(echo "$VER" | cut -d. -f1-2 | tr . _)\"" \
				"$ROOT/usr/include/boost/version.hpp"
			test -L "$ROOT/usr/lib/libboost_filesystem.so"
			test -f "$ROOT/usr/lib/libboost_filesystem.a"
			test -f "$ROOT/usr/lib/cmake/Boost-$VER/BoostConfig.cmake"
			test -x "$ROOT/usr/bin/b2"
			test -L "$ROOT/usr/bin/bjam"
			test -d "$ROOT/usr/share/boostbook/xsl"
			# kactivitymanagerd's use: header-only ranges, compiled against
			# the staged headers.
			printf '%s\n' '#include <boost/range/algorithm/find_if.hpp>' \
				'#include <vector>' \
				'int main() { std::vector<int> v{1, 2}; return *boost::find_if(v, [](int i) { return i > 1; }) - 2; }' \
				> boost-test.cpp
			g++ -std=c++20 -I"$ROOT/usr/include" boost-test.cpp -o boost-test
			./boost-test
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end

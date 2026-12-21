local version = ZOI.VERSION or "5.0.1"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitLab's archive of the release tag, as Fedora downloads it; the hash
-- matches Fedora's sources file (SHA512). Arch Linux builds the same tag
-- from git. Upstream signs nothing.
local sha512 =
	"5cb11c7f1945ae7f36c5deb067b8d5a962d2d3cff7d4dbec8a4ee255ee6aae1b7dbe6d5a6dcc6fe77554ef191e4101366bf79cfb34f5cf06a0e4de311afbeaf6"
-- The license texts upstream ships.
local licenses = { "APACHE", "BSD", "MINPACK", "MPL2", "README" }

-- Eigen, the C++ template library for linear algebra, as Arch Linux
-- builds it: the headers (with the unsupported modules), the CMake package
-- and pkg-config file, and Eigen's own BLAS and LAPACK libraries
-- (libeigen_blas, libeigen_lapack, shared and static; the Fortran parts of
-- LAPACK through gfortran). Krita (@main/kde/krita), MLT's Movit
-- (@main/movit) and OpenColorIO's tools build with it. Upstream's test
-- suite (thousands of compile-heavy programs, outside `all`) is not built,
-- as Arch Linux; test() compiles a program against the staged headers.

metadata({
	name = "eigen",
	repo = "main",
	version = version,
	revision = "1",
	description = "Lightweight C++ template library for vector and matrix math, a.k.a. linear algebra",
	website = "https://eigen.tuxfamily.org",
	git = "https://gitlab.com/libeigen/eigen",
	license = "MPL-2.0 AND Apache-2.0 AND BSD-3-Clause AND Minpack",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Eigen authors",
		website = "https://eigen.tuxfamily.org",
	},
	provides = { "libeigen_blas.so", "libeigen_lapack.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "eigen3-devel", pacman = "eigen", apt = "libeigen3-dev" },
	},
	tags = { "c++", "library", "header-only", "math", "linear-algebra" },
	sources = {
		{
			url = "https://gitlab.com/libeigen/eigen/-/archive/" .. version .. "/eigen-" .. version .. ".tar.bz2",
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
					"zoi:@core/gcc:gcc-fortran",
					"zoi:@core/ninja",
					"zoi:@core/patch",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libgfortran",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
		},
	},
})

local src = "eigen-" .. version

function prepare()
	once.run("prepared", function()
		-- Upstream's fix for pcmp_lt<Packet2l> on SSE2 (x86-64's baseline,
		-- without SSE4.2): the 64-bit compare was emulated with the low
		-- halves compared as signed, so min/max/clip/sign of int64 values
		-- whose low word has bit 31 set came out wrong
		-- (https://gitlab.com/libeigen/eigen/-/merge_requests/2831, commit
		-- 8cef20fd, merged after 5.0.1). The file is onnxruntime's backport
		-- to 5.0.1, verbatim (cmake/patches/eigen/sse2-pcmp-lt-int64-sign.patch
		-- at v1.32.0), which it applies to its bundled Eigen but not to the
		-- system one @main/onnxruntime builds with. Drop it with the next
		-- Eigen release.
		sh.run('patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/0001-sse2-pcmp-lt-int64-sign.patch"', { SRC = src })
	end)
end

function build()
	once.run("built", function()
		cmake.configure(src, "build", {})
		cmake.build("build")
	end)
end

function package()
	cmake.install("build")
	for _, l in ipairs(licenses) do
		zlicense(src .. "/COPYING." .. l)
	end
end

function test()
	-- A program built with the staged headers solves a linear system; the
	-- pkg-config file and CMake package name the version; the BLAS library
	-- exports the Fortran entry points.
	sh.run(
		[=[
		test -f "$ROOT/usr/include/eigen3/Eigen/Dense"
		test -f "$ROOT/usr/include/eigen3/unsupported/Eigen/FFT"
		test "$(PKG_CONFIG_SYSROOT_DIR="$ROOT" pkg-config --with-path="$ROOT/usr/share/pkgconfig" --modversion eigen3)" = "$VER"
		grep -qF "$VER" "$ROOT/usr/share/eigen3/cmake/Eigen3ConfigVersion.cmake"
		nm -D "$ROOT/usr/lib/libeigen_blas.so" | grep -q ' T dgemm_'
		test -e "$ROOT/usr/lib/libeigen_lapack.so"
		cat > eigen-test.cpp <<'CPP'
#include <Eigen/Dense>
int main()
{
	Eigen::Matrix3d a;
	a << 2, -1, 0, -1, 2, -1, 0, -1, 2;
	Eigen::Vector3d b(1, 0, 1);
	Eigen::Vector3d x = a.colPivHouseholderQr().solve(b);
	return (a * x - b).norm() < 1e-12 ? 0 : 1;
}
CPP
		g++ -std=c++17 -I"$ROOT/usr/include/eigen3" eigen-test.cpp -o eigen-test
		./eigen-test
	]=],
		{ VER = version }
	)
	return true
end

local version = ZOI.VERSION or "2.2.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The release tarball; the hash is the one in Fedora's sources file and
-- Gentoo's Manifest. Upstream signs nothing.
local sha512 =
	"bf519fbcbd0ee2d4624be72cde061a09d191ee5e56dc33984669393799b885c2164efc99dcef71307f8b50a9ccad945882376ace3d9a44ba7e1f25c20511aabd"

-- Ceres Solver, for large non-linear least squares problems, as Arch Linux
-- builds it: with SuiteSparse and LAPACK, for Eigen 5, without CUDA and
-- METIS. Blender's motion tracking uses it.
--   main: the library
--   dev:  the headers, the .so link and the CMake package

metadata({
	name = "ceres-solver",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	ci = {
		tags = {
			["linux-amd64"] = "saas-linux-large-amd64",
			linux = "saas-linux-large-amd64",
		},
	},
	description = "Solver for large non-linear optimization problems",
	website = "http://ceres-solver.org/",
	git = "https://github.com/ceres-solver/ceres-solver",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Google and the Ceres Solver authors",
		website = "http://ceres-solver.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libceres.so" },
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	sub_compat = {
		main = {
				libs = { "libceres.so.4" },
				hints = { dnf = "ceres-solver", pacman = "ceres-solver", apt = "libceres4t64" },
		},
	},
	tags = { "c++", "library", "math" },
	sources = {
		{
			-- Fedora's copy: upstream's site answers with its front page.
			url = "https://src.fedoraproject.org/repo/pkgs/rpms/ceres-solver/ceres-solver-"
				.. version .. ".tar.gz/sha512/" .. sha512 .. "/ceres-solver-" .. version .. ".tar.gz",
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
					"zoi:@core/gzip",
					"zoi:@core/ninja",
					"zoi:@core/tar",
					"zoi:@main/eigen",
					"zoi:@main/gflags:dev",
					"zoi:@main/glog:dev",
					"zoi:@main/lapack",
					"zoi:@main/lapack:blas",
					"zoi:@main/suitesparse:dev",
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
					"zoi:@main/gflags",
					"zoi:@main/glog",
					"zoi:@main/lapack",
					"zoi:@main/lapack:blas",
					"zoi:@main/suitesparse",
				},
			},
			dev = {
				required = {
					"zoi:@main/ceres-solver",
					"zoi:@main/eigen",
					"zoi:@main/gflags:dev",
					"zoi:@main/glog:dev",
					"zoi:@main/suitesparse:dev",
				},
			},
		},
	},
})

local src = "ceres-solver-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libceres.so",
}

function prepare()
	once.run("prepared", function()
		-- As Arch Linux, for Eigen 5: the version checks ask for 3.
		sh.run([[
			sed -i 's|Eigen3 3.3|Eigen3|g' "$SRC/CMakeLists.txt"
			sed -i 's|Eigen3 ${CERES_EIGEN_VERSION}|Eigen3|g' "$SRC/cmake/CeresConfig.cmake.in"
		]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DBUILD_BENCHMARKS=OFF",
			"-DBUILD_EXAMPLES=OFF",
			"-DBUILD_SHARED_LIBS=ON",
			"-DBUILD_TESTING=OFF",
			"-DEIGENMETIS=OFF",
			"-DEIGENSPARSE=ON",
			"-DUSE_CUDA=OFF",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "main" then
		files.remove(dev_files)
	else
		files.keep(dev_files)
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			readelf -d "$ROOT/usr/lib/libceres.so.4" | grep -q 'SONAME.*libceres\.so\.4'
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/ceres/ceres.h"
			test -f "$ROOT/usr/lib/cmake/Ceres/CeresConfig.cmake"
			test -L "$ROOT/usr/lib/libceres.so"
		]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end

local version = ZOI.VERSION or "3.2.2"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream publishes no release tarball or signature; this is GitHub's
-- archive of the v3.2.2 tag, pinned by hash. The hash matches Alpine
-- Linux's APKBUILD (sha512). Arch Linux builds 3.2.3 from git, for which no
-- tarball hash is published.
local sha512 =
	"492a624e4c0b59685d1ea58a3c2c63ddb4ba5ab9177c7d2a1b7e80be95d38ce02c74fafd2fe0982f7d21e5e75c938cc24a33a12d827dec32727cb8dcd5066450"

-- As Arch Linux builds it, with the Python bindings (-DPYTHON=ON: the
-- imath and imathnumpy modules on libPyImath, through Boost.Python and its
-- NumPy extension). For @main/openexr.
-- Split into main (libImath), python (libPyImath and the modules, Fedora's
-- python3-imath) and dev (headers, .so links, pkg-config and CMake files).

metadata({
	name = "imath",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "C++ library of 2D and 3D vector, matrix and math operations for computer graphics",
	website = "https://imath.readthedocs.io/",
	git = "https://github.com/AcademySoftwareFoundation/Imath",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Contributors to the OpenEXR Project",
		website = "https://www.openexr.com/",
	},
	sub_packages = { "main", "python", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		python = {},
		dev = {},
	},
	sub_provides = {
		main = { "libImath-3_2.so" },
		python = {},
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libImath-3_2.so.30" },
			hints = { dnf = "imath", pacman = "imath" },
		},
		python = {
			hints = { dnf = "python3-imath", pacman = "imath" },
		},
	},
	tags = { "c++", "library", "math", "graphics" },
	sources = {
		{
			url = "https://github.com/AcademySoftwareFoundation/Imath/archive/refs/tags/v" .. version .. ".tar.gz",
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
					-- the Python bindings
					"zoi:@core/python",
					"zoi:@main/boost",
					"zoi:@main/boost:dev",
					"zoi:@main/python/numpy",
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
				},
			},
			python = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/python",
					"zoi:@main/boost",
					"zoi:@main/imath",
					"zoi:@main/python/numpy",
				},
			},
			dev = {
				required = {
					"zoi:@main/imath",
				},
				optional = {
					"zoi:@main/imath:python: building against PyImath",
				},
			},
		},
	},
})

local src = "Imath-" .. version
local python_files = {
	"usr/lib/libPyImath*.so.*",
	"usr/lib/python3*",
}
local dev_files = {
	"usr/include",
	"usr/lib/libImath.so",
	"usr/lib/libImath-*.so",
	"usr/lib/libPyImath*.so",
	"usr/lib/pkgconfig",
	"usr/lib/cmake",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", { "-DPYTHON=ON", "-DBUILD_TESTING=ON" })
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "main" then
		files.remove(dev_files)
		files.remove(python_files)
	elseif sub == "python" then
		files.keep(python_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/LICENSE.md")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			ctest --test-dir build --output-on-failure -j"$(nproc)"
			ls "$ROOT"/usr/lib/libImath-*.so.* >/dev/null
			test -z "$(ls "$ROOT"/usr/lib/libPyImath*.so.* 2>/dev/null)"
		]],
		-- The staged modules: a vector's length, and a NumPy view of a
		-- V3f array.
		python = [[
			site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
			LD_LIBRARY_PATH="$ROOT/usr/lib:$(dirname "$(find "$PWD/build" -name 'libImath-*.so.*' | head -1)")" \
				PYTHONPATH="$site" python3 -c "
import imath, imathnumpy
assert abs(imath.V3f(3, 4, 0).length() - 5) < 1e-6
a = imath.V3fArray(4)
assert imathnumpy.arrayToNumpy(a).shape == (4, 3)
"
		]],
		dev = [[
			test -f "$ROOT/usr/include/Imath/ImathVec.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion Imath)" = "$VER"
			test -f "$ROOT/usr/lib/cmake/Imath/ImathConfig.cmake"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end

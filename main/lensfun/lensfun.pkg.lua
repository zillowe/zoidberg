local version = ZOI.VERSION or "0.3.4"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- GitHub's tag archive; the hash matches Fedora's sources file and Alpine
-- Linux's APKBUILD (SHA512). Upstream does not sign releases.
local sha512 =
	"4db9a08d51ba50c7c2ff528d380bb28e34698b2bb5c40e5f3deeaa5544c888ac7e0f638bbc3f33a4f75dbb67e0425ca36ce6d8cd1d8c043a4173a2df47de08c6"

-- Lensfun, the database of camera lenses and the library that corrects
-- their distortion, vignetting and chromatic aberration (digiKam's lens
-- auto-correction uses it), as Arch Linux builds it: with Arch's patch
-- (patches/fix-python-module-install.patch, matching Arch Linux's
-- sha256sums) so the Python module of the database update scripts is
-- built as a wheel, -fno-delete-null-pointer-checks, and upstream's tests
-- (Arch Linux builds without them).
--   main: the library, the lens database and the update scripts with
--         their Python module
--   dev:  the header, the .so link and the pkg-config file

metadata({
	name = "lensfun",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Database of photographic lenses and a library that allows advanced access to the database",
	website = "https://lensfun.github.io/",
	git = "https://github.com/lensfun/lensfun",
	license = "LGPL-3.0-only AND GPL-3.0-only AND CC-BY-SA-3.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Lensfun project",
		website = "https://lensfun.github.io/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "g-lensfun-update-data", "lensfun-add-adapter", "lensfun-update-data" },
		dev = {},
	},
	sub_provides = {
		main = { "liblensfun.so" },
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
			libs = { "liblensfun.so.1" },
			hints = { dnf = "lensfun", pacman = "lensfun", apt = "liblensfun1" },
		},
	},
	tags = { "c++", "library", "photography", "lens-correction" },
	sources = {
		{
			url = "https://github.com/lensfun/lensfun/archive/v" .. version .. "/lensfun-" .. version .. ".tar.gz",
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
					"zoi:@core/glib2:devel",
					"zoi:@core/libpng",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/installer",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
				},
				optional = {
					"zoi:@core/python: lensfun-update-data and lensfun-add-adapter",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/lensfun",
				},
			},
		},
	},
})

local src = "lensfun-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/pkgconfig",
	"usr/lib/liblensfun.so",
}

function prepare()
	once.run("prepared", function()
		sh.run(
			[[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/fix-python-module-install.patch"]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			-- As Arch Linux: the Python module is installed as a wheel
			-- below; upstream's CMakeLists predates CMake 3.5.
			"-DCMAKE_CXX_FLAGS=-fno-delete-null-pointer-checks",
			"-DINSTALL_PYTHON_MODULE=OFF",
			"-DCMAKE_POLICY_VERSION_MINIMUM=3.5",
			"-DBUILD_TESTS=ON",
		})
		cmake.build("build")
		python.build("build/apps")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "main" then
		python.install("build/apps")
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/docs/lgpl-3.0.txt")
	zlicense(src .. "/docs/gpl-3.0.txt")
	zlicense(src .. "/docs/cc-by-sa-3.0.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests, then the staged library, database and module.
		main = [[
			ctest --test-dir build --output-on-failure
			test -e "$ROOT/usr/lib/liblensfun.so.1"
			test -f "$ROOT/usr/share/lensfun/version_1/slr-canon.xml"
			test -x "$ROOT/usr/bin/lensfun-update-data"
			site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
			PYTHONPATH="$site" python3 -c 'import lensfun'
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/lensfun/lensfun.h"
			test -L "$ROOT/usr/lib/liblensfun.so"
			grep -q "^Version: $VER" "$ROOT/usr/lib/pkgconfig/lensfun.pc"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end

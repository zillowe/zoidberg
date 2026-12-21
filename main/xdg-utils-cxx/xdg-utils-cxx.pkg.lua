local version = ZOI.VERSION or "1.0.1"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Debian's copy of the 1.0.1 release (GitHub's archive of the v1.0.1 tag);
-- the hash matches Debian's xdg-utils-cxx_1.0.1-3.2.dsc (SHA256). Upstream
-- signs nothing (Arch Linux builds the git tag).
local sha256 = "2cdeda2385faa0ce496a5b276f5145f2dfb3f67ee77789cf8f57752abc83e69b"

-- A C++ implementation of the freedesktop.org base directory and desktop
-- entry specifications, as Arch Linux builds it: shared libraries
-- (XDG_UTILS_SHARED), installed to /usr/lib (upstream commit 1b17ced4,
-- which Arch Linux cherry-picks; done with sed here), with CMake 4's
-- policy floor raised as Arch Linux does. @main/libappimage uses it. The
-- libraries have no SONAME (upstream sets no version), so they stay in
-- main. Upstream's tests download and build GoogleTest at configure time
-- (Arch Linux builds without them), so test() checks the staged files.
--   main: the libraries
--   dev:  the headers and CMake package

metadata({
	name = "xdg-utils-cxx",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Implementation of the FreeDesktop specifications to be used in C++ projects",
	website = "https://github.com/azubieta/xdg-utils-cxx",
	git = "https://github.com/azubieta/xdg-utils-cxx",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Alexis López Zubieta",
		website = "https://github.com/azubieta",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libXdgUtilsBaseDir.so", "libXdgUtilsDesktopEntry.so" },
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
			files = { "/usr/lib/libXdgUtilsDesktopEntry.so" },
			hints = { pacman = "xdg-utils-cxx", apt = "libxdg-utils-cxx1" },
		},
	},
	tags = { "c++", "library", "freedesktop", "xdg" },
	sources = {
		{
			url = "https://deb.debian.org/debian/pool/main/x/xdg-utils-cxx/xdg-utils-cxx_" .. version .. ".orig.tar.gz",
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
					"zoi:@core/ninja",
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
			dev = {
				required = {
					"zoi:@main/xdg-utils-cxx",
				},
			},
		},
	},
})

local src = "xdg-utils-cxx-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
}

function prepare()
	once.run("prepared", function()
		-- Upstream commit 1b17ced4: the libraries go to /usr/lib, not
		-- /usr/lib/XdgUtils, so that programs find them.
		sh.run(
			[[sed -i 's|${CMAKE_INSTALL_LIBDIR}/XdgUtils)|${CMAKE_INSTALL_LIBDIR})|' "$SRC/src/CMakeLists.txt"
			grep -q 'set(PROJECT_INSTALL_LIBDIR ${CMAKE_INSTALL_LIBDIR})' "$SRC/src/CMakeLists.txt"]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DXDG_UTILS_SHARED=ON",
			"-DXDG_UTILS_TESTS=OFF",
			-- Upstream asks for CMake 3.0, which CMake 4 refuses (as Arch Linux).
			"-DCMAKE_POLICY_VERSION_MINIMUM=3.5",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			test -f "$ROOT/usr/lib/libXdgUtilsBaseDir.so"
			test -f "$ROOT/usr/lib/libXdgUtilsDesktopEntry.so"
			nm -D --defined-only "$ROOT/usr/lib/libXdgUtilsBaseDir.so" | grep -q 'XdgUtils7BaseDir'
			test ! -e "$ROOT/usr/include"
			test ! -e "$ROOT/usr/lib/XdgUtils"
		]],
		dev = [[
			test -f "$ROOT/usr/include/XdgUtils/BaseDir/BaseDir.h"
			test -f "$ROOT/usr/include/XdgUtils/DesktopEntry/DesktopEntry.h"
			test -f "$ROOT/usr/lib/cmake/XdgUtils/XdgUtilsConfig.cmake"
			grep -q '/lib/libXdgUtilsDesktopEntry.so' "$ROOT/usr/lib/cmake/XdgUtils/XdgUtilsDesktopEntry-noconfig.cmake"
		]],
	}
	sh.run(checks[sub])
	return true
end

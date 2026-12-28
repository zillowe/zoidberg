local version = ZOI.VERSION or "26.08"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag; the hash is the one in Fedora's
-- sources file. Upstream signs nothing.
local sha512 =
	"82f7bb4f77b295be79cd36f591f242276d36c0d589b0fca383344c27e70daf7e29151bf587528bb2fc2b2a8b974387a253993ace3caf5f79ae70f9ebbc71cf1a"

-- OpenUSD, Pixar's scene description, as Arch Linux builds it (one library,
-- the Python modules, Hydra with OpenGL), without the viewer usdview and
-- the plugins for Alembic, Draco, Embree and OSL, which nothing packaged
-- uses. 26.08 and not the newest: Blender 5.3 (@main/blender) is made for
-- it. The files go where Arch puts them: the plugins to
-- /usr/lib/usd/plugin, the CMake package to /usr/lib/cmake/pxr. The patch
-- is Fedora's, upstream's pull request 3903: security fixes for the
-- OpenEXR that is part of the source (CVE-2025-64181 and others).
--   main: the library, the plugins, the Python modules and the programs
--   dev:  the headers and the CMake package

metadata({
	name = "usd",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	ci = {
		tags = {
			["linux-amd64"] = "saas-linux-2xlarge-amd64",
			linux = "saas-linux-2xlarge-amd64",
		},
		timeout = "3h",
	},
	description = "Universal Scene Description, for exchanging 3D scenes",
	website = "https://openusd.org/",
	git = "https://github.com/PixarAnimationStudios/OpenUSD",
	license = "LicenseRef-TOST-1.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Pixar",
		website = "https://openusd.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "sdfdump", "sdffilter", "usdcat", "usddiff", "usddumpcrate", "usdedit", "usdgenschemafromsdr", "usdresolve", "usdstitch", "usdstitchclips", "usdtree", "usdupdatecrate" },
		dev = {},
	},
	sub_provides = {
		main = { "libusd_ms.so" },
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	sub_compat = {
		main = {
				commands = { "usdcat" },
				libs = { "libusd_ms.so" },
				hints = { dnf = "usd", pacman = "usd", apt = "usd-tools" },
		},
	},
	tags = { "c++", "python", "library", "cli", "graphics", "3d" },
	sources = {
		{
			url = "https://github.com/PixarAnimationStudios/OpenUSD/archive/v" .. version .. "/OpenUSD-" .. version .. ".tar.gz",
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
					"zoi:@core/gzip",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/python",
					"zoi:@core/python/jinja2",
					"zoi:@core/tar",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxt:dev",
					-- Asked for with OpenVDB support, used by nothing.
					"zoi:@main/boost:dev",
					"zoi:@main/imath:dev",
					"zoi:@main/libglvnd",
					"zoi:@main/materialx",
					"zoi:@main/materialx:dev",
					"zoi:@main/onetbb:dev",
					"zoi:@main/opencolorio:dev",
					"zoi:@main/openimageio",
					"zoi:@main/openimageio:dev",
					"zoi:@main/opensubdiv:dev",
					"zoi:@main/openvdb:dev",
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
					"zoi:@core/python",
					"zoi:@core/xorg/libx11",
					"zoi:@main/imath",
					"zoi:@main/libglvnd",
					"zoi:@main/materialx",
					"zoi:@main/onetbb",
					"zoi:@main/opencolorio",
					"zoi:@main/openimageio",
					"zoi:@main/opensubdiv",
					"zoi:@main/openvdb",
				},
				optional = {
					"zoi:@core/python/jinja2: usdGenSchema",
				},
			},
			dev = {
				required = {
					"zoi:@core/python",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@main/imath:dev",
					"zoi:@main/libglvnd",
					"zoi:@main/materialx:dev",
					"zoi:@main/onetbb:dev",
					"zoi:@main/opencolorio:dev",
					"zoi:@main/openimageio:dev",
					"zoi:@main/opensubdiv:dev",
					"zoi:@main/openvdb:dev",
					"zoi:@main/usd",
				},
			},
		},
	},
})

local src = "OpenUSD-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
}

function prepare()
	once.run("prepared", function()
		sh.run([[
			cd "$SRC"
			patch -Np1 -i "$PKGLUADIR/patches/pr-3903.patch"
			sed -i 's|plugin/usd|lib/usd/plugin|g' cmake/macros/Private.cmake cmake/macros/Public.cmake
			sed -i \
				-e 's|DESTINATION "${CMAKE_INSTALL_PREFIX}"|DESTINATION "lib/cmake/pxr"|' \
				-e 's|DESTINATION "cmake"|DESTINATION "lib/cmake/pxr"|' \
				pxr/CMakeLists.txt
			sed -i \
				-e 's|${PXR_CMAKE_DIR}/cmake|${PXR_CMAKE_DIR}|' \
				-e 's|${PXR_CMAKE_DIR}/include|/usr/include|' \
				-e 's|EXACT COMPONENTS|COMPONENTS|' \
				pxr/pxrConfig.cmake.in
		]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			-- Upstream's optimisation (-O3).
			"-DCMAKE_BUILD_TYPE=Release",
			"-DCMAKE_SKIP_INSTALL_RPATH=ON",
			"-DCMAKE_SKIP_RPATH=ON",
			"-DPXR_BUILD_DOCUMENTATION=OFF",
			"-DPXR_BUILD_EXAMPLES=OFF",
			"-DPXR_BUILD_IMAGING=ON",
			"-DPXR_BUILD_MONOLITHIC=ON",
			"-DPXR_BUILD_OPENCOLORIO_PLUGIN=ON",
			"-DPXR_BUILD_OPENIMAGEIO_PLUGIN=ON",
			"-DPXR_BUILD_TESTS=OFF",
			"-DPXR_BUILD_TUTORIALS=OFF",
			"-DPXR_BUILD_USD_IMAGING=ON",
			"-DPXR_BUILD_USD_TOOLS=ON",
			"-DPXR_BUILD_USDVIEW=OFF",
			"-DPXR_ENABLE_MATERIALX_SUPPORT=ON",
			"-DPXR_ENABLE_OPENVDB_SUPPORT=ON",
			"-DPXR_ENABLE_PYTHON_SUPPORT=ON",
			"-DPXR_INSTALL_LOCATION=/usr/lib/usd/plugin",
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

	zlicense(src .. "/LICENSE.txt")
	zlicense(src .. "/NOTICE.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged Python modules and library: a scene with a sphere, written
		-- as binary and converted to text with usdcat.
		main = [[
			tmp="$(mktemp -d)"
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			export PXR_PLUGINPATH_NAME="$ROOT/usr/lib/usd:$ROOT/usr/lib/usd/plugin"
			site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
			PYTHONPATH="$site" python3 - "$tmp/a.usdc" <<'PY'
import sys
from pxr import Usd, UsdGeom
stage = Usd.Stage.CreateNew(sys.argv[1])
UsdGeom.Sphere.Define(stage, "/Ball").GetRadiusAttr().Set(2)
stage.GetRootLayer().Save()
PY
			"$ROOT/usr/bin/usdcat" "$tmp/a.usdc" | grep -q 'def Sphere "Ball"'
			rm -r "$tmp"
			test -f "$ROOT/usr/lib/libusd_ms.so"
			test -d "$ROOT/usr/lib/usd/plugin"
			test ! -e "$ROOT/usr/plugin"
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/pxr/usd/usd/stage.h"
			test -f "$ROOT/usr/lib/cmake/pxr/pxrTargets.cmake"
			grep -q '{PXR_CMAKE_DIR}/pxrTargets.cmake' "$ROOT/usr/lib/cmake/pxr/pxrConfig.cmake"
		]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end

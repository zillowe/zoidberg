local version = ZOI.VERSION or "1.39.6"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The release tarball; the hash is the one in Fedora's sources file.
-- Upstream signs it with Sigstore only.
local sha512 =
	"799e963971eee024310526b044426c529f981b6b2a3b45e11781f05a3aa39b8de8cef8d6f63141be303e3f2de840bfd2f13b63edfe221d3d4d8f36faace1230a"
-- The digest GitHub publishes for the file.
local sha256 = "cc2df074d7f85fc7268a361aed68b277222e2d2b5fd67636c047e2d7b97b2ca8"

-- MaterialX, materials that renderers and 3D programs share, with Fedora's
-- patches for the usual directories. Without the viewer and the graph
-- editor, which need sources that the tarball does not have, and the Python
-- bindings, which nothing packaged uses. OpenUSD (@main/usd) and Blender
-- use it.
--   main: the libraries, the standard material library and the resources
--   dev:  the headers, the .so links and the CMake package

metadata({
	name = "materialx",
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
	description = "Open standard for materials in computer graphics",
	website = "https://materialx.org/",
	git = "https://github.com/AcademySoftwareFoundation/MaterialX",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The MaterialX project",
		website = "https://materialx.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libMaterialXCore.so" },
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	sub_compat = {
		main = {
				libs = { "libMaterialXCore.so.1" },
				hints = { dnf = "materialx", pacman = "materialx", apt = "libmaterialx1" },
		},
	},
	tags = { "c++", "library", "graphics" },
	sources = {
		{
			url = "https://github.com/AcademySoftwareFoundation/MaterialX/releases/download/v"
				.. version
				.. "/MaterialX-"
				.. version
				.. ".tar.gz",
			sha512 = sha512,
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
					"zoi:@core/patch",
					"zoi:@core/tar",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxt:dev",
					"zoi:@main/libglvnd",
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
					"zoi:@core/xorg/libx11",
					"zoi:@core/xorg/libxt",
					"zoi:@main/libglvnd",
				},
			},
			dev = {
				required = {
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxt:dev",
					"zoi:@main/libglvnd",
					"zoi:@main/materialx",
				},
			},
		},
	},
})

local src = "MaterialX-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libMaterialX*.so",
}

function prepare()
	once.run("prepared", function()
		sh.run([[
			cd "$SRC"
			patch -Np1 -i "$PKGLUADIR/patches/gnuinstalldirs.patch"
			patch -Np1 -i "$PKGLUADIR/patches/fix-install-paths.patch"
			# The CMake package still names the old directory.
			sed -i 's|@PACKAGE_CMAKE_INSTALL_PREFIX@/resources|@PACKAGE_CMAKE_INSTALL_PREFIX@/share/materialx/resources|' cmake/modules/MaterialXConfig.cmake.in
		]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DCMAKE_SKIP_INSTALL_RPATH=ON",
			"-DMATERIALX_BUILD_GRAPH_EDITOR=OFF",
			"-DMATERIALX_BUILD_PYTHON=OFF",
			"-DMATERIALX_BUILD_SHARED_LIBS=ON",
			"-DMATERIALX_BUILD_TESTS=OFF",
			"-DMATERIALX_BUILD_USE_CCACHE=OFF",
			"-DMATERIALX_BUILD_VIEWER=OFF",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	sh.run([[
		rm -f "$ROOT/usr/share/materialx/libraries/README.md"
		# As Fedora: upstream left this moved header behind, but empty.
		old="$ROOT/usr/include/MaterialXGenShader/HwShaderGenerator.h"
		if [ -f "$old" ] && [ ! -s "$old" ]; then
			printf '#pragma once\n#include <MaterialXGenHw/HwShaderGenerator.h>\n' > "$old"
		fi
	]])
	if sub == "main" then
		files.remove(dev_files)
	else
		files.keep(dev_files)
	end

	zlicense(src .. "/LICENSE")
	zlicense(src .. "/THIRD-PARTY.md")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			for f in "$ROOT"/usr/lib/libMaterialX*.so.1; do
				if LD_LIBRARY_PATH="$ROOT/usr/lib" ldd "$f" | grep 'not found'; then exit 1; fi
			done
			test -s "$ROOT/usr/share/materialx/libraries/stdlib/stdlib_defs.mtlx"
			test -d "$ROOT/usr/share/materialx/resources"
			readelf -d "$ROOT/usr/lib/libMaterialXCore.so.1" | grep -q 'SONAME.*libMaterialXCore\.so\.1'
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -s "$ROOT/usr/include/MaterialXCore/Document.h"
			test -s "$ROOT/usr/include/MaterialXGenHw/HwShaderGenerator.h"
			grep -q 'share/materialx/resources' "$ROOT/usr/lib/cmake/MaterialX/MaterialXConfig.cmake"
			test -L "$ROOT/usr/lib/libMaterialXCore.so"
		]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end

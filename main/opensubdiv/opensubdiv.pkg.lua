local version = ZOI.VERSION or "3.8.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag; the hash is the one in Arch Linux's
-- PKGBUILD. Upstream signs nothing.
local sha512 =
	"b929aa638cb60ce3dd9e03dc6d1b981f793f5671448aedeb5f3bdfd9297e7e6ee114f1a7bf91c6f708045f8cb1e320afd3c25168e7dd0fa9dffaedad4dd0a66f"
local tag = version:gsub("%.", "_")

-- OpenSubdiv, Pixar's subdivision surfaces, as Arch Linux builds it, but
-- without CUDA and with oneTBB instead of OpenMP, as Blender builds its own.
-- OpenUSD (@main/usd) and Blender use it.
--   main: the libraries (CPU and OpenGL)
--   dev:  the headers, the .so links, the static libraries (which the CMake
--         package names) and the CMake package

metadata({
	name = "opensubdiv",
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
	description = "Subdivision surface evaluation on the CPU and GPU",
	website = "https://graphics.pixar.com/opensubdiv/",
	git = "https://github.com/PixarAnimationStudios/OpenSubdiv",
	license = "LicenseRef-TOST-1.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Pixar",
		website = "https://graphics.pixar.com/opensubdiv/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libosdCPU.so", "libosdGPU.so" },
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	sub_compat = {
		main = {
				libs = { "libosdCPU.so.3.8.0" },
				hints = { dnf = "opensubdiv", pacman = "opensubdiv", apt = "libosdcpu3.6.0" },
		},
	},
	tags = { "c++", "library", "graphics" },
	sources = {
		{
			url = "https://github.com/PixarAnimationStudios/OpenSubdiv/archive/v" .. tag .. ".tar.gz",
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
					"zoi:@core/tar",
					"zoi:@main/libglvnd",
					"zoi:@main/onetbb:dev",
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
					"zoi:@main/libglvnd",
					"zoi:@main/onetbb",
				},
			},
			dev = {
				required = {
					"zoi:@main/libglvnd",
					"zoi:@main/onetbb:dev",
					"zoi:@main/opensubdiv",
				},
			},
		},
	},
})

local src = "OpenSubdiv-" .. tag
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libosdCPU.a",
	"usr/lib/libosdCPU.so",
	"usr/lib/libosdGPU.a",
	"usr/lib/libosdGPU.so",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			-- Upstream's optimisation (-O3), as in Arch.
			"-DCMAKE_BUILD_TYPE=Release",
			"-DCMAKE_SKIP_INSTALL_RPATH=ON",
			"-DNO_CLEW=ON",
			"-DNO_CUDA=ON",
			"-DNO_DOC=ON",
			"-DNO_EXAMPLES=ON",
			"-DNO_GLEW=ON",
			"-DNO_GLFW=ON",
			"-DNO_GLFW_X11=ON",
			"-DNO_GLTESTS=ON",
			"-DNO_OMP=ON",
			"-DNO_OPENCL=ON",
			"-DNO_PTEX=ON",
			"-DNO_REGRESSION=ON",
			"-DNO_TESTS=ON",
			"-DNO_TUTORIALS=ON",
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
		main = [[
			for lib in CPU GPU; do
				readelf -d "$ROOT/usr/lib/libosd$lib.so.$VER" | grep -q "SONAME.*libosd$lib.so.$VER"
			done
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/opensubdiv/far/topologyRefiner.h"
			test -f "$ROOT/usr/lib/cmake/OpenSubdiv/OpenSubdivConfig.cmake"
			test -L "$ROOT/usr/lib/libosdCPU.so"
		]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end

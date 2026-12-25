local version = ZOI.VERSION or "7.9.3"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag; the hash is the one in Fedora 45's
-- sources file. Upstream signs nothing.
local tag = string.gsub(version, "%.", "_")
local sha512 =
	"65935a2f46021e2b9a7dd2a218515c06925454855a8cc952fcbd1cccbfd5c8d605ed8f1d930d2aec87ef172ded551d0a237fad128319fb9cbcabdc755aa0aa67"

-- Open CASCADE Technology, the 3D CAD kernel of FreeCAD, at Arch Linux's
-- version (upstream also has 8.0, which Arch does not use yet). Left out,
-- unlike in Arch: DRAW, upstream's Tcl test program, the VTK bridge (VTK's
-- own Open CASCADE reader would make the two depend on each other), and
-- glTF, which needs RapidJSON (no release since 2016). The resource files
-- are compiled in, so Arch's /etc/profile.d script, which mostly serves
-- DRAW, is not needed.
--   main: the libraries and their resource files
--   dev:  the headers, the .so links and the CMake package

metadata({
	name = "opencascade",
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
	description = "3D CAD modelling kernel and data exchange libraries",
	website = "https://dev.opencascade.org/",
	git = "https://github.com/Open-Cascade-SAS/OCCT",
	license = "LGPL-2.1-only WITH OCCT-exception-1.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "OPEN CASCADE SAS",
		website = "https://dev.opencascade.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libTKernel.so" },
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	sub_compat = {
		main = {
				libs = { "libTKernel.so.7.9" },
				hints = { dnf = "opencascade", pacman = "opencascade", apt = "libocct-foundation-7.9" },
		},
	},
	tags = { "c++", "library", "cad", "graphics" },
	sources = {
		{
			url = "https://github.com/Open-Cascade-SAS/OCCT/archive/refs/tags/V"
				.. tag
				.. "/opencascade-"
				.. version
				.. ".tar.gz",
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
					"zoi:@core/fontconfig",
					"zoi:@core/freetype2",
					"zoi:@core/gcc",
					"zoi:@core/gzip",
					"zoi:@core/ninja",
					"zoi:@core/sed",
					"zoi:@core/tar",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxext:dev",
					"zoi:@main/libglvnd",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/python",
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/fontconfig",
					"zoi:@core/freetype2",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/xorg/libx11",
					"zoi:@main/libglvnd",
				},
			},
			dev = {
				required = {
					"zoi:@core/fontconfig",
					"zoi:@core/freetype2",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@main/libglvnd",
					"zoi:@main/opencascade",
				},
			},
		},
	},
})

local src = "OCCT-" .. tag
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libTK*.so",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			-- Upstream's release settings, but with exceptions, as in Arch.
			"-DCMAKE_BUILD_TYPE=Release",
			"-DBUILD_MODULE_Draw=OFF",
			"-DBUILD_RELEASE_DISABLE_EXCEPTIONS=OFF",
			"-DUSE_FFMPEG=OFF",
			"-DUSE_FREEIMAGE=OFF",
			"-DUSE_RAPIDJSON=OFF",
			"-DUSE_TBB=OFF",
			"-DUSE_TK=OFF",
			"-DUSE_VTK=OFF",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	-- As Arch Linux: no scripts for an unpacked upstream build, and CMake
	-- files that name the directories they were installed to.
	sh.run([[
		rm -f "$ROOT"/usr/bin/*.sh
		sed -i 's/\\\${OCCT_INSTALL_BIN_LETTER}//' "$ROOT"/usr/lib/cmake/opencascade/*.cmake
	]])
	if sub == "main" then
		files.remove(dev_files)
	else
		files.keep(dev_files)
	end

	zlicense(src .. "/LICENSE_LGPL_21.txt")
	zlicense(src .. "/OCCT_LGPL_EXCEPTION.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Every staged library loads, with its symbols resolved.
		main = [[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			for l in "$ROOT"/usr/lib/libTK*.so.7.9; do
				LD_BIND_NOW=1 python3 -I -c 'import ctypes, sys; ctypes.CDLL(sys.argv[1])' "$l"
			done
			readelf -d "$ROOT/usr/lib/libTKernel.so.7.9" | grep -q 'SONAME.*libTKernel\.so\.7\.9'
			test -e "$ROOT/usr/lib/libTKDESTEP.so.7.9"
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/opencascade/Standard_Version.hxx"
			grep -q "\"$VER\"" "$ROOT/usr/include/opencascade/Standard_Version.hxx"
			test -f "$ROOT/usr/lib/cmake/opencascade/OpenCASCADEConfig.cmake"
			if grep -q OCCT_INSTALL_BIN_LETTER "$ROOT"/usr/lib/cmake/opencascade/*.cmake; then exit 1; fi
		]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end

local version = ZOI.VERSION or "1.16.2.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag; the hash is the one in Fedora's
-- sources file. Upstream signs its own tarball with Sigstore only.
local sha512 =
	"0f57d497ec6183ffd85a7c93199fcb5286d2f8e418d636ceb8fc69f8f621f08f9d7fa7def80f1af6057b76f732561fa42ed0f989343fb8a7fb3183c1331084fc"

-- Open Shading Language, the language for materials in renderers, as Arch
-- Linux builds it, but without the Qt program osltoy, the Python bindings
-- and OptiX. Shaders are compiled for the CPU with LLVM while rendering;
-- a new LLVM version needs a rebuild. Blender's Cycles uses it.
--   main: the libraries, the compiler oslc, oslinfo and the shaders
--   dev:  the headers, the .so links, the CMake package and the pkg-config
--         files

metadata({
	name = "openshadinglanguage",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	ci = {
		tags = {
			["linux-amd64"] = "saas-linux-xlarge-amd64",
			linux = "saas-linux-xlarge-amd64",
		},
		timeout = "3h",
	},
	description = "Language and library for programmable shading",
	website = "https://github.com/AcademySoftwareFoundation/OpenShadingLanguage",
	git = "https://github.com/AcademySoftwareFoundation/OpenShadingLanguage",
	license = "BSD-3-Clause AND Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Open Shading Language project",
		website = "https://github.com/AcademySoftwareFoundation/OpenShadingLanguage",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "oslc", "oslinfo" },
		dev = {},
	},
	sub_provides = {
		main = { "liboslexec.so" },
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	sub_compat = {
		main = {
				commands = { "oslc" },
				libs = { "liboslexec.so.1.16" },
				hints = { dnf = "openshadinglanguage", pacman = "openshadinglanguage", apt = "osl-tools" },
		},
	},
	tags = { "c++", "library", "cli", "compiler", "graphics" },
	sources = {
		{
			url = "https://github.com/AcademySoftwareFoundation/OpenShadingLanguage/archive/v" .. version .. "/OpenShadingLanguage-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bison",
					"zoi:@core/cmake",
					"zoi:@core/flex",
					"zoi:@core/gcc",
					"zoi:@core/gzip",
					"zoi:@core/llvm",
					"zoi:@core/llvm:clang",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/tar",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
					"zoi:@main/imath:dev",
					"zoi:@main/openimageio",
					"zoi:@main/openimageio:dev",
					"zoi:@main/pugixml:dev",
					"zoi:@main/robin-map",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/pkgconf",
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/llvm:clang-libs",
					"zoi:@core/llvm:libs",
					"zoi:@main/imath",
					"zoi:@main/openimageio",
					"zoi:@main/pugixml",
				},
			},
			dev = {
				required = {
					"zoi:@main/imath:dev",
					"zoi:@main/openimageio:dev",
					"zoi:@main/openshadinglanguage",
				},
			},
		},
	},
})

local src = "OpenShadingLanguage-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libosl*.so",
	"usr/lib/pkgconfig",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			-- LLVM's headers and the shaders' bitcode are C++17.
			"-DCMAKE_CXX_STANDARD=17",
			"-DCMAKE_SKIP_INSTALL_RPATH=ON",
			"-DINSTALL_DOCS=OFF",
			"-DOSL_BUILD_TESTS=OFF",
			"-DOSL_USE_OPTIX=OFF",
			"-DSTOP_ON_WARNING=OFF",
			"-DUSE_PYTHON=OFF",
			"-DUSE_QT=OFF",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	-- Build files that upstream installs in the wrong place, as in Arch.
	sh.run([[rm -rf "$ROOT/usr/build-scripts" "$ROOT/usr/cmake"]])
	if sub == "main" then
		files.remove(dev_files)
	else
		files.keep(dev_files)
	end

	zlicense(src .. "/LICENSE.md")
	zlicense(src .. "/THIRD-PARTY.md")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- A shader, compiled and read back with the staged programs.
		main = [[
			tmp="$(mktemp -d)"
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			printf 'shader tint(color Tint = 0.5, output color Out = 0) { Out = Tint * noise(P); }\n' > "$tmp/tint.osl"
			"$ROOT/usr/bin/oslc" -I"$ROOT/usr/share/OSL/shaders" -o "$tmp/tint.oso" "$tmp/tint.osl"
			"$ROOT/usr/bin/oslinfo" "$tmp/tint.oso" | grep -q 'shader "tint"'
			rm -r "$tmp"
			unset LD_LIBRARY_PATH
			readelf -d "$ROOT/usr/lib/liboslexec.so.1.16" | grep -q 'SONAME.*liboslexec\.so\.1\.16'
			test ! -e "$ROOT/usr/include"
		]],
		-- pkg-config's version leaves out the last of the four numbers.
		dev = [[
			test -f "$ROOT/usr/include/OSL/oslexec.h"
			test -f "$ROOT/usr/lib/cmake/OSL/OSLConfig.cmake"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion oslexec)" = "${VER%.*}"
		]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end

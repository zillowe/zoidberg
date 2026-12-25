local version = ZOI.VERSION or "1.1.60"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball, pinned by Arch Linux's sha512sums (Fedora
-- packages a later git archive instead). Arch Linux also checks its
-- signature, by Rylie Pavlik (45207B2B1E53E1F2755FF63CC5A2D593A61DBC9D),
-- whose signing subkey expired on 2026-12-02 (on keys.openpgp.org and
-- keyserver.ubuntu.com): Sequoia's policy accepts no signing key of it
-- today, so the hash is pinned without the signature check.
local sha512 =
	"cfb661729c7b79a2b8ad12b441fab1327814de020df987b8855e6e53b0a760651819fc08b10b46653e5cebac0167e0f089a1f05c494007f229f24ff1ef83c455"

-- As Arch Linux builds it: the shared OpenXR loader on the system JsonCpp,
-- the API layers (API dump, core and best-practices validation), the
-- runtime listing tools and the hello_xr sample (Xlib presentation; OpenGL
-- and Vulkan graphics), with the loader tests. Qt Quick 3D XR
-- (@main/kde/qt6-quick3d) links the loader.
--   main: libopenxr_loader, the API layers and their manifests, the tools
--   dev:  the headers, .so link, pkg-config and CMake files

metadata({
	name = "openxr",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "An open standard for virtual reality and augmented reality platforms and devices",
	website = "https://www.khronos.org/openxr/",
	git = "https://github.com/KhronosGroup/OpenXR-SDK-Source",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Khronos Group",
		website = "https://www.khronos.org/openxr/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "hello_xr", "openxr_runtime_list", "openxr_runtime_list_json" },
		dev = {},
	},
	sub_provides = {
		main = { "libopenxr_loader.so" },
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	ci = {
		-- The generated validation layer is one 5-million-line assembly:
		-- the small runner's memory is not enough.
		tags = {
			["linux-amd64"] = "saas-linux-medium-amd64",
			linux = "saas-linux-medium-amd64",
		},
	},
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libopenxr_loader.so.1" },
			hints = { dnf = "openxr-libs", pacman = "openxr", apt = "libopenxr-loader1" },
		},
	},
	tags = { "c++", "library", "vr", "xr", "khronos" },
	sources = {
		{
			url = "https://github.com/KhronosGroup/OpenXR-SDK-Source/releases/download/release-"
				.. version
				.. "/OpenXR-SDK-Source-release-"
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
					"zoi:@core/gcc",
					-- hello_xr's shaders
					"zoi:@core/glslang",
					"zoi:@core/jsoncpp",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/vulkan-headers",
					"zoi:@core/vulkan-icd-loader",
					"zoi:@core/wayland",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxrandr:dev",
					"zoi:@core/xorg/libxxf86vm:dev",
					"zoi:@main/libglvnd",
					"zoi:@main/mesa",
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
					"zoi:@core/jsoncpp",
					"zoi:@core/vulkan-icd-loader",
					"zoi:@core/xorg/libx11",
					"zoi:@core/xorg/libxrandr",
					"zoi:@core/xorg/libxxf86vm",
					"zoi:@main/libglvnd",
				},
			},
			dev = {
				required = {
					"zoi:@main/openxr",
				},
			},
		},
	},
})

local src = "OpenXR-SDK-Source-release-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libopenxr_loader.so",
	"usr/lib/pkgconfig",
	"usr/lib/cmake",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DCMAKE_BUILD_TYPE=Release",
			"-DBUILD_TESTS=ON",
			"-DPRESENTATION_BACKEND=xlib",
			"-DDYNAMIC_LOADER=ON",
			"-DBUILD_WITH_SYSTEM_JSONCPP=ON",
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
		-- Upstream's loader tests, then the staged loader and tools (no
		-- runtime is installed, so the listing reports none).
		main = [[
			ctest --test-dir build --output-on-failure -j"$(nproc)"
			test -e "$ROOT/usr/lib/libopenxr_loader.so.1"
			readelf -d "$ROOT/usr/lib/libopenxr_loader.so.1" | grep -q 'libjsoncpp'
			test -s "$ROOT/usr/share/openxr/1/api_layers/explicit.d/XrApiLayer_core_validation.json"
			test -x "$ROOT/usr/bin/openxr_runtime_list"
		]],
		dev = [[
			test -f "$ROOT/usr/include/openxr/openxr.h"
			# The version of the API: 1.1, also in 1.1.60.
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion openxr)" = "${VER%.*}"
			test -f "$ROOT/usr/lib/cmake/openxr/OpenXRConfig.cmake"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end

local version = ZOI.VERSION or "7.387.0"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The hash matches Arch Linux's PKGBUILD and Alpine Linux's APKBUILD
-- (sha512) for VideoLAN's GitLab archive of the tag. Upstream publishes no
-- signature.
local sha512 =
	"57db9dd1526345dd95033fb4ae0db0ae8ae311973a3159307b67fd5504dad7810ed406f76c8ab7e952f7556e598cccaeb4abe6d2f5f623a73ed63418442337ae"

-- As Arch Linux builds it: Vulkan, glslang and shaderc, Little CMS,
-- libdovi, libunwind and xxHash, no Direct3D or demos, with upstream's
-- tests and Arch Linux's glslang linking fix (patches/, matching its
-- sha512sums), including the OpenGL backend: its GL/EGL loader is
-- generated with glad (@core/python/glad) against libglvnd's headers, and
-- loads the drivers with dlopen() at run time (gl-proc-addr). FFmpeg uses
-- libplacebo through Vulkan.
-- core/ffmpeg links it (--enable-libplacebo, the libplacebo filter).

metadata({
	name = "libplacebo",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "GPU-accelerated video and image rendering primitives (mpv's renderer)",
	website = "https://code.videolan.org/videolan/libplacebo",
	git = "https://code.videolan.org/videolan/libplacebo.git",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Niklas Haas and the libplacebo contributors",
		website = "https://code.videolan.org/videolan/libplacebo",
	},
	-- main: libplacebo.so.387
	-- dev: the headers, libplacebo.so and the pkg-config file
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libplacebo.so" },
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
			libs = { "libplacebo.so." .. version:match("^%d+%.(%d+)") },
			hints = { dnf = "libplacebo", pacman = "libplacebo" },
		},
	},
	tags = { "c", "library", "graphics", "video", "vulkan", "gpu" },
	sources = {
		{
			url = "https://code.videolan.org/videolan/libplacebo/-/archive/v"
				.. version
				.. "/libplacebo-v"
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
					"zoi:@core/gcc",
					"zoi:@core/glslang",
					"zoi:@core/lcms2:dev",
					"zoi:@core/libdovi:dev",
					"zoi:@core/libunwind",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					-- the OpenGL loader generator
					"zoi:@core/python/glad",
					"zoi:@core/python/jinja2",
					"zoi:@core/python/markupsafe",
					"zoi:@core/shaderc",
					"zoi:@core/vulkan-headers",
					"zoi:@core/vulkan-icd-loader",
					"zoi:@core/xxhash",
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
					"zoi:@core/glslang",
					"zoi:@core/lcms2",
					"zoi:@core/libdovi",
					"zoi:@core/libunwind",
					"zoi:@core/shaderc",
					"zoi:@core/vulkan-icd-loader",
				},
			},
			dev = {
				required = {
					"zoi:@core/libplacebo",
					-- its headers include Vulkan's and libdovi's
					"zoi:@core/libdovi:dev",
					"zoi:@core/vulkan-headers",
					-- Its .pc files require these.
					"zoi:@core/lcms2:dev",
				},
			},
		},
	},
})

local src = "libplacebo-v" .. version

function prepare()
	once.run("prepared", function()
		sh.run([[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/fix_glslang_linking.patch"]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		sh.run([[
			export CXXFLAGS="${CXXFLAGS:-} -I/usr/include/glslang"
			meson setup "$SRC" build --prefix=/usr --libdir=lib --libexecdir=lib --sbindir=bin \
				--buildtype=plain --auto-features=enabled --wrap-mode=nodownload -Db_pie=true \
				-Dvulkan=enabled -Dvk-proc-addr=enabled -Dglslang=enabled -Dshaderc=enabled \
				-Dlcms=enabled -Ddovi=enabled -Dlibdovi=enabled -Dunwind=enabled -Dxxhash=enabled \
				-Dopengl=enabled -Dgl-proc-addr=enabled -Dd3d11=disabled \
				-Ddemos=false -Dtests=true -Dbench=false -Dfuzz=false
		]], { SRC = src })
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.keep({ "usr/lib/libplacebo.so.*" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/libplacebo.so", "usr/lib/pkgconfig" })
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (the GPU ones skip themselves without a Vulkan
		-- device), then the staged library's links.
		main = [[
			meson test -C build --print-errorlogs --no-rebuild
			for lib in libvulkan libshaderc libdovi liblcms2; do
				readelf -d "$ROOT"/usr/lib/libplacebo.so.* | grep -q "$lib"
			done
			nm -D "$ROOT"/usr/lib/libplacebo.so.* | grep -q ' pl_opengl_create'
		]],
		dev = [[
			test -f "$ROOT/usr/include/libplacebo/vulkan.h"
			test -f "$ROOT/usr/include/libplacebo/opengl.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libplacebo)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end

local version = ZOI.VERSION or "1.3.0"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitLab's archive of the release tag; the hash matches Alpine Linux's
-- APKBUILD (sha512). Arch Linux builds the same tag from git. Upstream
-- signs nothing.
local sha512 =
	"07db533d9050158b0dbbf7453a9cb803e7bcca9ebc78d74aac78f51a158202117d8b5aff4063e1a5361461d4fbaa5ead0aa667f8341e9dcbda83c032f4e052aa"

-- virglrenderer, the host side of virtio-gpu 3D: it runs a guest's OpenGL
-- (virgl) and Vulkan (Venus) command streams on the host GPU, for QEMU's
-- virtio-gpu-gl devices. As Arch Linux builds it: EGL and GLX, Venus (with
-- the render server; libvulkan is loaded at run time), hardware video
-- through VA-API, the DRM native-context renderers (amdgpu, panfrost,
-- asahi, msm, i915), Sysprof tracing and upstream's unit tests.
--   main: libvirglrenderer, the Venus render server (virgl_render_server)
--         and the vtest server (virgl_test_server)
--   dev:  its headers, .so link and pkg-config file

metadata({
	name = "virglrenderer",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A virtual 3D GPU library, that allows the guest operating system to use the host GPU to accelerate 3D rendering",
	website = "https://virgil3d.github.io/",
	git = "https://gitlab.freedesktop.org/virgl/virglrenderer",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The virglrenderer contributors",
		website = "https://gitlab.freedesktop.org/virgl/virglrenderer",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "virgl_test_server" },
		dev = {},
	},
	sub_provides = {
		main = { "libvirglrenderer.so" },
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
			libs = { "libvirglrenderer.so.1" },
			hints = { dnf = "virglrenderer", pacman = "virglrenderer", apt = "libvirglrenderer1" },
		},
	},
	tags = { "c", "library", "graphics", "virtualization", "opengl", "vulkan" },
	sources = {
		{
			url = "https://gitlab.freedesktop.org/virgl/virglrenderer/-/archive/virglrenderer-"
				.. version
				.. "/virglrenderer-virglrenderer-"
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
					-- the unit tests
					"zoi:@core/check",
					"zoi:@core/gcc",
					"zoi:@core/libdrm",
					"zoi:@core/libsysprof-capture",
					"zoi:@core/libva",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					-- Venus's protocol generator
					"zoi:@core/python/pyyaml",
					"zoi:@core/vulkan-headers",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@main/libepoxy",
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
					"zoi:@core/glibc",
					"zoi:@core/libdrm",
					"zoi:@core/libva",
					"zoi:@core/xorg/libx11",
					"zoi:@main/libepoxy",
					"zoi:@main/mesa",
				},
				optional = {
					"zoi:@core/vulkan-icd-loader: Venus (Vulkan) contexts",
				},
			},
			dev = {
				required = {
					"zoi:@main/virglrenderer",
				},
			},
		},
	},
})

local src = "virglrenderer-virglrenderer-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libvirglrenderer.so",
	"usr/lib/pkgconfig",
}

function build()
	once.run("built", function()
		-- Arch Linux's options. The native-context renderers are guest
		-- drivers' host halves, built on every architecture.
		meson.setup(src, "build", {
			"-Ddrm-renderers=amdgpu-experimental,panfrost-experimental,asahi,msm,i915-experimental",
			"-Dtests=true",
			"-Dtracing=sysprof",
			"-Dvenus=true",
			"-Dvideo=true",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "main" then
		-- Upstream's unit tests on a surfaceless EGL display (Mesa's
		-- software rendering without a GPU), as Arch Linux runs them; then
		-- the staged library and servers.
		sh.run([[VRENDTEST_USE_EGL_SURFACELESS=1 meson test -C build --print-errorlogs]])
		sh.run([[
			lib="$ROOT/usr/lib/libvirglrenderer.so.1"
			test -e "$lib"
			for dep in libepoxy libdrm libva; do
				readelf -d "$lib" | grep -q "NEEDED.*$dep"
			done
			nm -D --defined-only "$lib" | grep -qw virgl_renderer_init
			test -x "$ROOT/usr/lib/virgl_render_server"
			test -x "$ROOT/usr/bin/virgl_test_server"
		]])
	elseif sub == "dev" then
		-- (the pkg-config version is the library's, not the release's)
		sh.run([[
			test -f "$ROOT/usr/include/virgl/virglrenderer.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" virglrenderer
		]])
	end
	return true
end

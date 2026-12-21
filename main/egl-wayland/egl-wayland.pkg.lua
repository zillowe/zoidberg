local version = ZOI.VERSION or "1.1.24"
local meson = REQUIRE("meson")
local sh = REQUIRE("sh")
-- GitHub's archive of the 1.1.24 tag, pinned by hash; it matches Gentoo's
-- Manifest (SHA512). Upstream publishes no signature (Arch Linux builds the
-- git tag).
local sha512 =
	"04502474317204e55b85ec6db74c584002155ff58e28e36d09a35b8ed1cf267c7a66d38c167b81facb67e698d5455a921e30d2307b48376f3f45e98ac2539c4d"

-- As Arch Linux: the EGLStream-based Wayland external platform
-- (libnvidia-egl-wayland) and its EGL external platform description, built
-- against @main/libglvnd's EGL headers. It is loaded by EGL drivers that
-- implement the external platform interface (NVIDIA's); Mesa does not
-- use it.

metadata({
	name = "egl-wayland",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "EGLStream-based Wayland external platform",
	website = "https://github.com/NVIDIA/egl-wayland",
	git = "https://github.com/NVIDIA/egl-wayland",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "NVIDIA Corporation",
		website = "https://github.com/NVIDIA/egl-wayland",
	},
	provides = { "libnvidia-egl-wayland.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libnvidia-egl-wayland.so.1" },
		hints = { dnf = "egl-wayland", pacman = "egl-wayland", apt = "libnvidia-egl-wayland1" },
	},
	tags = { "c", "library", "egl", "wayland", "graphics" },
	sources = {
		{
			url = "https://github.com/NVIDIA/egl-wayland/archive/refs/tags/" .. version .. ".tar.gz",
			name = "egl-wayland-" .. version .. ".tar.gz",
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
					"zoi:@core/libdrm",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/wayland",
					"zoi:@core/wayland-protocols",
					"zoi:@main/eglexternalplatform",
					"zoi:@main/libglvnd",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/libdrm",
			"zoi:@core/wayland",
			"zoi:@main/eglexternalplatform",
		},
	},
})

local src = "egl-wayland-" .. version

function build()
	meson.setup(src, "build", {})
	meson.compile("build")
end

function package()
	meson.install("build")
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests (as Arch Linux's check()), then the staged library
	-- exports the external platform entry point named in its description.
	sh.run([[
		meson test -C build --print-errorlogs
		lib="$ROOT/usr/lib/libnvidia-egl-wayland.so.1"
		test -e "$lib"
		nm -D --defined-only "$lib" | grep -q ' loadEGLExternalPlatform$'
		grep -q 'libnvidia-egl-wayland.so.1' "$ROOT"/usr/share/egl/egl_external_platform.d/*nvidia_wayland.json
	]])
	return true
end

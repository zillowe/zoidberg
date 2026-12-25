local version = ZOI.VERSION or "1.0.7"
local meson = REQUIRE("meson")
local sh = REQUIRE("sh")
-- GitHub's archive of the v1.0.7 tag, pinned by hash; it matches Gentoo's
-- Manifest (SHA512). Upstream publishes no signature (Arch Linux builds the
-- git tag or the same archive).
local sha512 =
	"1c7b8c8902a9cf4c08dab34b07889d746cd74eee7858c0dd0f44c18d1af1796097b35ab27648e03d98c360f30d444f6128036b11a882067ec1c3fb9023fd23aa"

-- As Arch Linux: the Xlib and XCB external platforms
-- (libnvidia-egl-xlib, libnvidia-egl-xcb) and their platform descriptions,
-- which NVIDIA's EGL driver loads for EGL on X11 (Xwayland included). Built
-- against @main/mesa's libgbm and @main/libglvnd's EGL headers.
-- @extra/nvidia-utils (NVIDIA's proprietary driver) depends on it.

metadata({
	name = "egl-x11",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "NVIDIA Xlib and XCB EGL platform library",
	website = "https://github.com/NVIDIA/egl-x11",
	git = "https://github.com/NVIDIA/egl-x11",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "NVIDIA Corporation",
		website = "https://github.com/NVIDIA/egl-x11",
	},
	provides = { "libnvidia-egl-xlib.so", "libnvidia-egl-xcb.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libnvidia-egl-xlib.so.1", "libnvidia-egl-xcb.so.1" },
		hints = { pacman = "egl-x11", apt = "libnvidia-egl-xlib1" },
	},
	tags = { "c", "library", "egl", "x11", "graphics" },
	sources = {
		{
			url = "https://github.com/NVIDIA/egl-x11/archive/refs/tags/" .. "v" .. version .. ".tar.gz",
			name = "egl-x11-" .. version .. ".tar.gz",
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
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxcb:dev",
					"zoi:@core/xorg/xorgproto",
					"zoi:@main/eglexternalplatform",
					"zoi:@main/libglvnd",
					"zoi:@main/mesa",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/libdrm",
			"zoi:@core/xorg/libx11",
			"zoi:@core/xorg/libxcb",
			"zoi:@main/eglexternalplatform",
			"zoi:@main/mesa",
		},
	},
})

local src = "egl-x11-" .. version

function build()
	meson.setup(src, "build", {})
	meson.compile("build")
end

function package()
	meson.install("build")
	zlicense(src .. "/LICENSE")
end

function test()
	-- The staged libraries export the external platform entry point, and
	-- their platform descriptions name them.
	sh.run([[
		test -e "$ROOT/usr/lib/libnvidia-egl-xlib.so.1"
		nm -D --defined-only "$ROOT/usr/lib/libnvidia-egl-xlib.so.1" | grep -q ' loadEGLExternalPlatform$'
		grep -rq 'libnvidia-egl-xlib.so.1' "$ROOT/usr/share/egl/egl_external_platform.d"
		test -e "$ROOT/usr/lib/libnvidia-egl-xcb.so.1"
		nm -D --defined-only "$ROOT/usr/lib/libnvidia-egl-xcb.so.1" | grep -q ' loadEGLExternalPlatform$'
		grep -rq 'libnvidia-egl-xcb.so.1' "$ROOT/usr/share/egl/egl_external_platform.d"
	]])
	return true
end

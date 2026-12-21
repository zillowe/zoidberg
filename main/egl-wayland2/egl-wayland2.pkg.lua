local version = ZOI.VERSION or "1.0.3"
local meson = REQUIRE("meson")
local sh = REQUIRE("sh")
-- GitHub's archive of the v1.0.3 tag, pinned by hash; it matches Gentoo's
-- Manifest (SHA512). Upstream publishes no signature (Arch Linux builds the
-- git tag or the same archive).
local sha512 =
	"c02f49f3cb8c89561d81564749e6c7ea271651b701795cacd56c756fe4e0674aa3bde149a1e1ec33530501576e46b25f3341e5e91ff52ae79fcc98ef112705b9"

-- As Arch Linux: NVIDIA's second Wayland external platform
-- (libnvidia-egl-wayland2, on dma-buf and explicit sync instead of
-- EGLStreams) and its platform description, which newer NVIDIA drivers
-- prefer over @main/egl-wayland. Built against @main/mesa's libgbm and
-- @main/libglvnd's EGL headers.
-- @extra/nvidia-utils (NVIDIA's proprietary driver) depends on it.

metadata({
	name = "egl-wayland2",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "EGLStream-based Wayland external platform (2)",
	website = "https://github.com/NVIDIA/egl-wayland2",
	git = "https://github.com/NVIDIA/egl-wayland2",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "NVIDIA Corporation",
		website = "https://github.com/NVIDIA/egl-wayland2",
	},
	provides = { "libnvidia-egl-wayland2.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libnvidia-egl-wayland2.so.1" },
		hints = { pacman = "egl-wayland2", apt = "libnvidia-egl-wayland21" },
	},
	tags = { "c", "library", "egl", "wayland", "graphics" },
	sources = {
		{
			url = "https://github.com/NVIDIA/egl-wayland2/archive/refs/tags/" .. "v" .. version .. ".tar.gz",
			name = "egl-wayland2-" .. version .. ".tar.gz",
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
					"zoi:@main/mesa",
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
			"zoi:@main/mesa",
		},
	},
})

local src = "egl-wayland2-" .. version

function build()
	meson.setup(src, "build", {})
	meson.compile("build")
end

function package()
	meson.install("build")
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests (as Arch Linux's check()), then the staged library
	-- exports the external platform entry point, and its platform
	-- description names it.
	sh.run([[
		meson test -C build --print-errorlogs
		test -e "$ROOT/usr/lib/libnvidia-egl-wayland2.so.1"
		nm -D --defined-only "$ROOT/usr/lib/libnvidia-egl-wayland2.so.1" | grep -q ' loadEGLExternalPlatform$'
		grep -rq 'libnvidia-egl-wayland2.so.1' "$ROOT/usr/share/egl/egl_external_platform.d"
	]])
	return true
end

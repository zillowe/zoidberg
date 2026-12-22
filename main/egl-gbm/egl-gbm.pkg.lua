local version = ZOI.VERSION or "1.1.4"
local meson = REQUIRE("meson")
local sh = REQUIRE("sh")
-- GitHub's archive of the 1.1.4 tag, pinned by hash; it matches Gentoo's
-- Manifest (SHA512). Upstream publishes no signature (Arch Linux builds the
-- git tag or the same archive).
local sha512 =
	"c451148f475445eb2d97f88aec41e780919af158a7ee5464fb935b1d9b90d53c66c390326ec8f3aaea3355a272c210bfb0bf785dbb85874512a5af71e894b644"

-- As Arch Linux: the GBM external platform (libnvidia-egl-gbm), which
-- NVIDIA's EGL driver loads to run Wayland compositors and other GBM
-- clients, and Arch Linux's platform description (files/15_nvidia_gbm.json,
-- the file from Arch Linux's package, checked against its sha256), which
-- upstream does not install. Built against @main/mesa's libgbm and
-- @main/libglvnd's EGL headers.
-- @extra/nvidia-utils (NVIDIA's proprietary driver) depends on it.

metadata({
	name = "egl-gbm",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "The GBM EGL external platform library",
	website = "https://github.com/NVIDIA/egl-gbm",
	git = "https://github.com/NVIDIA/egl-gbm",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "NVIDIA Corporation",
		website = "https://github.com/NVIDIA/egl-gbm",
	},
	provides = { "libnvidia-egl-gbm.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libnvidia-egl-gbm.so.1" },
		hints = { dnf = "egl-gbm", pacman = "egl-gbm", apt = "libnvidia-egl-gbm1" },
	},
	tags = { "c", "library", "egl", "gbm", "graphics" },
	sources = {
		{
			url = "https://github.com/NVIDIA/egl-gbm/archive/refs/tags/" .. version .. ".tar.gz",
			name = "egl-gbm-" .. version .. ".tar.gz",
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
			"zoi:@main/eglexternalplatform",
			"zoi:@main/mesa",
		},
	},
})

local src = "egl-gbm-" .. version

function build()
	meson.setup(src, "build", {})
	meson.compile("build")
end

function package()
	meson.install("build")
	sh.run([[install -Dm644 "$PKGLUADIR/files/15_nvidia_gbm.json" -t "$ROOT/usr/share/egl/egl_external_platform.d"]])
	zlicense(src .. "/COPYING")
end

function test()
	-- The staged libraries export the external platform entry point, and
	-- their platform descriptions name them.
	sh.run([[
		test -e "$ROOT/usr/lib/libnvidia-egl-gbm.so.1"
		nm -D --defined-only "$ROOT/usr/lib/libnvidia-egl-gbm.so.1" | grep -q ' loadEGLExternalPlatform$'
		grep -rq 'libnvidia-egl-gbm.so.1' "$ROOT/usr/share/egl/egl_external_platform.d"
	]])
	return true
end

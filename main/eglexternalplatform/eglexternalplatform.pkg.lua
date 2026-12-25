local version = ZOI.VERSION or "1.2.1"
local sh = REQUIRE("sh")
-- GitHub's archive of the 1.2.1 tag, pinned by hash; it matches Gentoo's
-- Manifest (SHA512). Upstream publishes no signature (Arch Linux builds the
-- git tag).
local sha512 =
	"d3292d0f913d11e931e360c77d87cbe580aee8a7a078d6e8d180619a24e21edc67c64c4446b988fc78450f0ce472a5300eb1a7951e7908f864325b4c06a97e32"

-- As Arch Linux: the EGL external platform interface headers, installed in
-- /usr/include/EGL, and their pkg-config file, for @main/egl-wayland.

metadata({
	name = "eglexternalplatform",
	repo = "main",
	version = version,
	revision = "1",
	description = "EGL External Platform interface",
	website = "https://github.com/NVIDIA/eglexternalplatform",
	git = "https://github.com/NVIDIA/eglexternalplatform",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "NVIDIA Corporation",
		website = "https://github.com/NVIDIA/eglexternalplatform",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "eglexternalplatform-devel", pacman = "eglexternalplatform" },
	},
	tags = { "c", "headers", "egl", "graphics" },
	sources = {
		{
			url = "https://github.com/NVIDIA/eglexternalplatform/archive/refs/tags/" .. version .. ".tar.gz",
			name = "eglexternalplatform-" .. version .. ".tar.gz",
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
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					-- the EGL headers, for test()
					"zoi:@main/libglvnd",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@main/libglvnd",
		},
	},
})

local src = "eglexternalplatform-" .. version

function build()
	-- arch-meson's defaults (as lua-utils/meson.lua), with Arch Linux's
	-- include directory.
	sh.run(
		[[
		meson setup "$SRC" build --prefix=/usr --libdir=lib --buildtype=plain \
			--wrap-mode=nodownload --includedir=/usr/include/EGL
		meson compile -C build
	]],
		{ SRC = src }
	)
end

function package()
	sh.run([[meson install -C build --destdir "$ROOT"]])
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests, then a program compiles against the staged headers
	-- through pkg-config.
	sh.run(
		[[
		meson test -C build --print-errorlogs
		w="$(mktemp -d "$PWD/eglexternalplatform-test.XXXXXX")"
		printf '#include <eglexternalplatform.h>\nint main(void) { return EGL_EXTERNAL_PLATFORM_VERSION_MAJOR < 1; }\n' > "$w/t.c"
		export PKG_CONFIG_PATH="$ROOT/usr/share/pkgconfig:$ROOT/usr/lib/pkgconfig" PKG_CONFIG_SYSROOT_DIR="$ROOT"
		# The interface's version: 1.2, also in 1.2.1.
		test "$(pkg-config --modversion eglexternalplatform)" = "${VER%.*}"
		cc $(pkg-config --cflags eglexternalplatform) "$w/t.c" -o "$w/t"
		"$w/t"
		rm -rf "$w"
	]],
		{ VER = version }
	)
	return true
end

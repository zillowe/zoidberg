local version = ZOI.VERSION or "2.24.0"
local meson = REQUIRE("meson")
local sh = REQUIRE("sh")
-- GitHub's archive of the 2.24.0 tag, pinned by hash; it matches Alpine
-- Linux's APKBUILD (sha512; Arch Linux pins it by sha256). Upstream
-- publishes no signature.
local sha512 =
	"299add13d11354d443422dfe7538d29290339ac3368849c544248b542da442f3a8b6fb50c0beb9b2d5c7f947510e1c480ec0bd99ce869c2ea80a45c3bb800f06"

-- As Arch Linux: vainfo and libva's other sample and test programs
-- (encoders, decoders, putsurface for DRM, X11 and Wayland), without
-- upstream's googletest-based test suite.

local programs = { "vainfo", "avcenc", "h264encode", "hevcencode", "jpegenc", "mpeg2vldemo", "vp9enc" }

metadata({
	name = "libva-utils",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Intel VA-API Media Applications and Scripts for libva",
	website = "https://github.com/intel/libva-utils",
	git = "https://github.com/intel/libva-utils",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Intel Corporation",
		website = "https://github.com/intel/libva-utils",
	},
	bins = programs,
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "vainfo" },
		hints = { dnf = "libva-utils", pacman = "libva-utils", apt = "vainfo" },
	},
	tags = { "c", "cli", "vaapi", "video", "hardware-acceleration" },
	sources = {
		{
			url = "https://github.com/intel/libva-utils/archive/" .. version .. "/libva-utils-" .. version .. ".tar.gz",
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
					"zoi:@core/libva",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/wayland",
					"zoi:@core/xorg/libx11:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/libdrm",
			"zoi:@core/libva",
			"zoi:@core/wayland",
			"zoi:@core/xorg/libx11",
		},
	},
})

local src = "libva-utils-" .. version

function build()
	meson.setup(src, "build", { "-Dtests=false" })
	meson.compile("build")
end

function package()
	meson.install("build")
	zlicense(src .. "/COPYING")
end

function test()
	-- The programs are staged and link libva; vainfo, given a device that
	-- has no VA-API driver, fails cleanly rather than crashing.
	sh.run(
		[[
		for p in $PROGRAMS; do
			test -x "$ROOT/usr/bin/$p"
		done
		readelf -d "$ROOT/usr/bin/vainfo" | grep -q 'libva.so.2'
		set +e
		LIBVA_DRIVER_NAME=zoi-none "$ROOT/usr/bin/vainfo" --display drm --device /dev/null >/dev/null 2>&1
		status=$?
		set -e
		test "$status" -gt 0 && test "$status" -lt 128
	]],
		{ PROGRAMS = table.concat(programs, " ") }
	)
	return true
end

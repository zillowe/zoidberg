local version = ZOI.VERSION or "1.3.0"
local meson = REQUIRE("meson")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Alpine Linux's APKBUILD
-- (sha512). Arch Linux builds the same release from its git tag and
-- checks no signature, so the hash pins it.
local sha512 =
	"45c930cf496ed7d6648eb472579298b76d8df6db6d877344f266272cacdecff6be34f4ee0483c951444225aee32c67cee5701553ab7afbd16ba71b1239bb08ac"

-- As Arch Linux: wayland-info, which lists the globals, outputs, input
-- devices and DMA-BUF formats of the running compositor (KInfoCenter's
-- Wayland page runs it), with its man page and the DRM lease and
-- linux-dmabuf details through libdrm. It needs a running compositor, so
-- test() checks the staged program instead.

metadata({
	name = "wayland-utils",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Wayland tools to display information about current compositor",
	website = "https://gitlab.freedesktop.org/wayland/wayland-utils",
	git = "https://gitlab.freedesktop.org/wayland/wayland-utils",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Wayland contributors",
		website = "https://wayland.freedesktop.org/",
	},
	bins = { "wayland-info" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "wayland-info" },
		hints = { dnf = "wayland-utils", pacman = "wayland-utils" },
	},
	tags = { "wayland", "cli", "diagnostics" },
	sources = {
		{
			url = "https://gitlab.freedesktop.org/wayland/wayland-utils/-/releases/"
				.. version
				.. "/downloads/wayland-utils-"
				.. version
				.. ".tar.xz",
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
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/libdrm",
			"zoi:@core/wayland",
		},
	},
})

local src = "wayland-utils-" .. version

function build()
	meson.setup(src, "build", {})
	meson.compile("build")
end

function package()
	meson.install("build")
	zlicense(src .. "/COPYING")
end

function test()
	sh.run([[
		b="$ROOT/usr/bin/wayland-info"
		test -x "$b"
		readelf -d "$b" | grep -q 'libwayland-client'
		readelf -d "$b" | grep -q 'libdrm'
		ls "$ROOT"/usr/share/man/man1/wayland-info.1* >/dev/null
	]])
	return true
end

local version = ZOI.VERSION or "1.14.0"
local meson = REQUIRE("meson")
local sh = REQUIRE("sh")
-- Matches Arch Linux's sha512sums.
local sha512 =
	"527a643ec805618f04967c88105347966fc54726edbd884631255eb8f71cd4fdcb661b2051cd724a979372dbc5a7e47c8ab68098fa8cd3fcdd9a5413db7e062c"
-- Upstream signs the release with 3C2C43D9447D5938EF4551EBE23B7E70B467F0BF
-- (Peter Hutterer, listed by Arch Linux), but that key is bound with SHA-1
-- self-signatures, which Zoi's verifier (Sequoia's standard policy)
-- rejects; the pinned hash is the trust anchor.

-- As Arch Linux builds it: the library, its headers and its three tools
-- (libevdev-tweak-device, mouse-dpi-tool, touchpad-edge-detector), without
-- the Doxygen API documentation.

metadata({
	name = "libevdev",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Wrapper library for evdev devices",
	website = "https://www.freedesktop.org/wiki/Software/libevdev/",
	git = "https://gitlab.freedesktop.org/libevdev/libevdev",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Peter Hutterer and the libevdev contributors",
		website = "https://www.freedesktop.org/wiki/Software/libevdev/",
	},
	bins = { "libevdev-tweak-device", "mouse-dpi-tool", "touchpad-edge-detector" },
	provides = { "libevdev.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libevdev.so.2" },
		hints = { dnf = "libevdev", pacman = "libevdev" },
	},
	tags = { "c", "library", "input", "evdev" },
	sources = {
		{
			url = "https://www.freedesktop.org/software/libevdev/libevdev-" .. version .. ".tar.xz",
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
					"zoi:@core/linux-api-headers",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					-- the event name tables are generated from the kernel
					-- headers
					"zoi:@core/python",
					-- upstream's leak checks of the tests
					"zoi:@core/valgrind",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
		},
	},
})

local src = "libevdev-" .. version

function build()
	meson.setup(src, "build", { "-Ddocumentation=disabled" })
	meson.compile("build")
end

function package()
	meson.install("build")
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests (as Arch Linux's check(); the ones that need
	-- /dev/uinput skip without it), then the staged library and tools.
	sh.run(
		[[
		meson test -C build --print-errorlogs
		test -e "$ROOT/usr/lib/libevdev.so.2"
		test -f "$ROOT/usr/include/libevdev-1.0/libevdev/libevdev.h"
		test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libevdev)" = "$VER"
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/libevdev-tweak-device" --help | grep -q -- '--resolution'
		ls "$ROOT"/usr/share/man/man1/libevdev-tweak-device.1* >/dev/null
	]],
		{ VER = version }
	)
	return true
end

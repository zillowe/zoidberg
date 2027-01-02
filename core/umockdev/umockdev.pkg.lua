local version = ZOI.VERSION or "0.21.0"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (a GitHub release asset); the hash matches
-- Gentoo's Manifest, Alpine Linux's APKBUILD and Fedora's sources file
-- (sha512). Upstream publishes no signature.
local sha512 =
	"95567c6d1d64d55ebc6937f6b28745e90dc8edea55ac7678ca3d0f27d690f6a21afd71d7c9225015a93c289b2f1f033e977c8f97acb0cd8b234cb9138a9ebb3c"

-- Records and mocks hardware devices (sysfs, uevents, ioctls, USB and
-- evdev) for bug reports and the test suites of libgudev, upower,
-- ModemManager, fwupd and others, as Arch Linux builds it (with the gtk-doc
-- API reference and the GObject introspection typelib, which g-ir-compiler
-- makes from valac's GIR), split into main and dev. umockdev is written in
-- Vala (valac); the GIR XML and the Vala API are installed in dev, the
-- typelib in main (fwupd's and others' Python tests load it). Upstream's
-- Python test of the typelib runs with PyGObject.

metadata({
	name = "umockdev",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Record and mock hardware devices for bug reports and regression tests",
	website = "https://github.com/martinpitt/umockdev",
	git = "https://github.com/martinpitt/umockdev",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Martin Pitt and the umockdev contributors",
		website = "https://github.com/martinpitt/umockdev",
	},
	-- main: libumockdev.so.0, the preload library, the UMockdev-1.0
	--       typelib and the umockdev-run, umockdev-record and
	--       umockdev-wrapper programs
	-- dev: the headers, libumockdev.so, pkg-config file, GIR and Vala API,
	--      and the API reference
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "umockdev-record", "umockdev-run", "umockdev-wrapper" },
		dev = {},
	},
	sub_provides = {
		main = { "libumockdev.so", "libumockdev-preload.so" },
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
			libs = { "libumockdev.so.0" },
			commands = { "umockdev-run" },
			hints = { dnf = "umockdev", pacman = "umockdev", apt = "umockdev" },
		},
	},
	tags = { "c", "vala", "library", "testing", "udev", "hardware" },
	sources = {
		{
			url = "https://github.com/martinpitt/umockdev/releases/download/"
				.. version
				.. "/umockdev-"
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
					"zoi:@core/glib2",
					"zoi:@core/glib2:dev",
					-- g-ir-compiler, for the typelib
					"zoi:@core/gobject-introspection",
					"zoi:@core/gtk-doc",
					"zoi:@core/libgudev",
					"zoi:@core/libpcap",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/systemd",
					"zoi:@core/vala",
					-- tests/test-umockdev.py loads the typelib
					"zoi:@main/python/pygobject",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					-- umockdev-wrapper is a shell script
					"zoi:@core/bash",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libpcap",
					"zoi:@core/systemd:libs",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:dev",
					"zoi:@core/umockdev",
				},
			},
		},
	},
})

local src = "umockdev-" .. version

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Dgtk_doc=true" })
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	local dev = {
		"usr/include",
		"usr/lib/libumockdev.so",
		"usr/lib/pkgconfig",
		"usr/share/gir-1.0",
		"usr/share/vala",
		"usr/share/gtk-doc",
	}
	if sub == "main" then
		files.remove(dev)
	elseif sub == "dev" then
		files.keep(dev)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "main" then
		-- Upstream's test suite, as Arch Linux runs it (it mocks /sys and
		-- /dev with the preload library, so it needs no hardware), the
		-- typelib's Python test included, which needs libgudev's typelib:
		-- libgudev is built after this package (its tests need umockdev),
		-- and its first published build has none.
		sh.run([[
			tests=""
			if [ ! -e /usr/lib/girepository-1.0/GUdev-1.0.typelib ]; then
				tests="umockdev-vala ioctl-tree umockdev umockdev-run static-code umockdev-record"
			fi
			meson test -C build --print-errorlogs $tests
		]])
		sh.run([[test -s "$ROOT/usr/lib/girepository-1.0/UMockdev-1.0.typelib"]])
		-- umockdev-run mocks a device for a command that reads it.
		sh.run([[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			export PATH="$ROOT/usr/bin:$PATH"
			cat > umockdev-test.umockdev <<'U'
P: /devices/zoi_test
E: SUBSYSTEM=zoi
A: answer=42
U
			umockdev-run -d umockdev-test.umockdev -- \
				sh -c 'test "$(cat /sys/devices/zoi_test/answer)" = 42'
		]])
	elseif sub == "dev" then
		sh.run([[
			test -f "$ROOT/usr/include/umockdev-1.0/umockdev.h"
			test -f "$ROOT/usr/share/gir-1.0/UMockdev-1.0.gir"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" umockdev-1.0
		]])
	end
	return true
end

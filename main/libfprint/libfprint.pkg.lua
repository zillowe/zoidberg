local version = ZOI.VERSION or "1.94.100"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitLab's archive of the v1.94.100 tag; the hash matches Fedora's sources
-- file (sha512). Arch Linux builds the git tag signed by Marco Trevisan
-- (D4C501DA48EB797A081750939449C2F50996635F), which needs a checkout.
local sha512 =
	"c7a167b849fd3cd0ccc861d4c021568209eedab038bbbff160825af41efaf5db55d1c38da98419fa034333820b90152dc94a975825d5d646f3f1ef7f8d04e299"

-- The fingerprint reader library fprintd uses, as Arch Linux builds it:
-- every driver, the udev rules and hwdb, GObject introspection data and the
-- gtk-doc reference, without installed tests. Split into:
--   main: libfprint-2.so.2, its typelib, udev rules and hwdb
--   dev:  its headers, libfprint-2.so, pkg-config file and GIR
--   docs: the API reference
-- Upstream's tests run as in Arch Linux: the driver tests replay USB and
-- SPI recordings with umockdev from Python (PyGObject, PyCairo); test()
-- also checks the staged library.

metadata({
	name = "libfprint",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Library for fingerprint readers",
	website = "https://fprint.freedesktop.org/",
	git = "https://gitlab.freedesktop.org/libfprint/libfprint",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The fprint project",
		website = "https://fprint.freedesktop.org/",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libfprint-2.so" },
		dev = {},
		docs = {},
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
			libs = { "libfprint-2.so.2" },
			hints = { dnf = "libfprint", pacman = "libfprint", apt = "libfprint-2-2" },
		},
	},
	tags = { "c", "library", "fingerprint", "hardware", "glib" },
	sources = {
		{
			url = "https://gitlab.freedesktop.org/libfprint/libfprint/-/archive/v"
				.. version
				.. "/libfprint-v"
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
					"zoi:@core/gcc",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/gtk-doc",
					"zoi:@core/libgudev",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/openssl",
					"zoi:@core/pixman:dev",
					"zoi:@core/pkgconf",
					"zoi:@core/systemd",
					"zoi:@main/libgusb:dev",
					-- upstream's tests
					"zoi:@core/python",
					"zoi:@core/umockdev",
					"zoi:@main/python/pycairo",
					"zoi:@main/python/pygobject",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libgudev",
					"zoi:@core/openssl",
					"zoi:@core/pixman",
					"zoi:@main/libgusb",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/libgusb:dev",
					"zoi:@main/libfprint",
				},
			},
			docs = {},
		},
	},
})

local src = "libfprint-v" .. version
local dev_files = { "usr/include", "usr/lib/libfprint-2.so", "usr/lib/pkgconfig", "usr/share/gir-1.0" }
local docs_files = { "usr/share/gtk-doc" }

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Ddrivers=all",
			"-Dinstalled-tests=false",
			"-Dintrospection=true",
			"-Ddoc=true",
			"-Dgtk-examples=false",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.remove(dev_files)
		files.remove(docs_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "docs" then
		files.keep(docs_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (Arch Linux's check()), then the staged files.
		main = [[
			meson test -C build --print-errorlogs
			test -e "$ROOT/usr/lib/libfprint-2.so.2"
			readelf -d "$ROOT/usr/lib/libfprint-2.so.2" | grep -q 'libgusb'
			ls "$ROOT"/usr/lib/udev/rules.d/*libfprint*.rules >/dev/null
			ls "$ROOT"/usr/lib/udev/hwdb.d/*libfprint* >/dev/null
			test -s "$ROOT/usr/lib/girepository-1.0/FPrint-2.0.typelib"
		]],
		dev = [[
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" libfprint-2
			test -s "$ROOT/usr/share/gir-1.0/FPrint-2.0.gir"
		]],
		docs = [[test -d "$ROOT/usr/share/gtk-doc/html/libfprint-2"]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end

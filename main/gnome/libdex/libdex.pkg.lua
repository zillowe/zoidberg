local version = ZOI.VERSION or "1.2.1"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Alpine Linux's APKBUILD
-- (sha512). GNOME publishes no signature for it (Arch Linux builds the git
-- tag).
local sha512 =
	"b0578e91487fd303490f6290bb05c78ab15ad9fe3b83036d0fa2fdfc5b8ec13c07de83dd383052317abe48210bb07e4a5c7ab8c282188b2dc1f3fd7859ee7e5e"
local series = version:match("^(%d+%.%d+)")

-- Deferred execution for GLib applications: futures, fibers, channels
-- and thread pools on io_uring (Sysprof, GNOME Builder, Manuals). Built as
-- Arch Linux builds it: liburing, eventfd and GDBus integration, sysprof
-- marks (-Dsysprof=true, @core/libsysprof-capture), introspection data,
-- the Vala API, the PyGObject overrides and the API reference
-- (-Ddocs=true, gi-docgen); upstream's tests run in test() as Arch runs
-- them (a session bus and Xvfb).
-- Split as Arch Linux's pkgbase:
--   main: the library, its typelib and the PyGObject overrides [libdex]
--   dev:  headers, .so link, pkg-config file, GIR and vapi
--   docs: the API reference [libdex-docs]

metadata({
	name = "libdex",
	repo = "main/gnome",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A library supporting deferred execution for GLib",
	website = "https://gitlab.gnome.org/GNOME/libdex",
	git = "https://gitlab.gnome.org/GNOME/libdex",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Christian Hergert and the libdex contributors",
		website = "https://gitlab.gnome.org/GNOME/libdex",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libdex-1.so" },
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
			libs = { "libdex-1.so.1" },
			hints = { dnf = "libdex", pacman = "libdex", apt = "libdex-1-1" },
		},
	},
	tags = { "c", "library", "async", "glib", "gnome" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/libdex/" .. series .. "/libdex-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/libdex/" .. series .. "/libdex-" .. version .. ".tar.xz",
			},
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
					"zoi:@core/gi-docgen",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/liburing",
					"zoi:@core/libsysprof-capture",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/vala",
					-- for the examples (built, not installed)
					"zoi:@main/libsoup3:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libatomic",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/liburing",
					-- the PyGObject overrides and the gdbus-codegen
					-- extension
					"zoi:@core/python",
					"zoi:@main/python/pygobject",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/gnome/libdex",
				},
			},
			docs = {},
		},
	},
	test = {
		required = {
			-- As Arch Linux's check(): a session bus and an X server.
			"zoi:@core/dbus",
			"zoi:@main/python/pygobject",
			"zoi:@main/python/python-dbusmock",
			"zoi:@main/xorg/xvfb",
		},
	},
})

local src = "libdex-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libdex-1.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
	"usr/share/vala",
}
local docs_files = { "usr/share/doc" }

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Ddocs=true", "-Dsysprof=true" })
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
		-- Upstream's tests, as Arch Linux runs them; then the staged
		-- library (io_uring and sysprof marks linked in) and overrides.
		main = [[
			dbus-run-session xvfb-run -a -s '-nolisten local +iglx -noreset' \
				meson test -C build --print-errorlogs
			lib="$(ls "$ROOT"/usr/lib/libdex-1.so.? | head -n1)"
			readelf -d "$lib" | grep -q 'liburing'
			nm -D "$lib" | grep -q ' T dex_future_new_for_boolean'
			test -s "$ROOT/usr/lib/girepository-1.0/Dex-1.typelib"
			ls "$ROOT"/usr/lib/python3*/site-packages/gi/overrides/Dex.py >/dev/null
		]],
		dev = [[
			test -f "$ROOT/usr/include/libdex-1/libdex.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libdex-1)" = "$VER"
			test -s "$ROOT/usr/share/gir-1.0/Dex-1.gir"
			test -s "$ROOT/usr/share/vala/vapi/libdex-1.vapi"
		]],
		docs = [[ls "$ROOT"/usr/share/doc/libdex-1/index.html >/dev/null]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end

local version = ZOI.VERSION or "3.58.2"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball (a meson-python sdist, which carries the
-- pythoncapi-compat and gobject-introspection-tests subprojects Arch Linux
-- fetches separately); the hash is GNOME's own checksum file
-- (pygobject-3.58.2.sha256sum on download.gnome.org). GNOME publishes no
-- signature for it (Arch Linux builds the signed git tag, which needs a
-- checkout).
local sha256 = "8247a76cf09b259e604d2d57320aecd5f4e904c20ce85604030f8678e3ea49e9"
local series = version:match("^(%d+%.%d+)")

-- Python bindings for GLib, GObject, GIO and every library with
-- introspection data (GTK, libadwaita, libnotify, NetworkManager, ...),
-- built with Meson as Arch Linux's python-gobject, with the cairo
-- integration (gi.repository.cairo, through pycairo). The gi package, its
-- C header and pkg-config file stay in one package, as Arch's. Upstream's
-- tests (with the gobject-introspection-tests libraries they build) run
-- with GTK 4 on an Xvfb display, as Arch Linux's check(); test() also uses
-- the staged module with GLib, GObject and Gio.
-- Split as Arch Linux:
--   main: the gi package, its C header and pkg-config file [python-gobject]
--   docs: the developer documentation, built with Sphinx and the PyData
--         theme (its intersphinx links to other projects need the network
--         and are left out, with warnings) [python-gobject-docs]

-- First build: while true, the tests go without @main/gnome/gtk4
-- (upstream's conftest.py makes Gtk and Gdk unavailable when their
-- typelibs are missing, and the tests that need them are skipped). GTK 4
-- needs this package to build, a cycle among packages never published
-- before.
-- The dependencies only the full build has are wrapped in
-- full_build_only(...), last in their lists. Set false after the first
-- publish (history rewrite second pass).
local first_build = false

-- Its arguments, or nothing while first_build is true.
local function full_build_only(...)
	if first_build then
		return
	end
	return ...
end

metadata({
	name = "pygobject",
	repo = "main/python",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "Python bindings for GLib, GObject, GIO and GTK",
	website = "https://pygobject.gnome.org/",
	git = "https://gitlab.gnome.org/GNOME/pygobject",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Christoph Reiter, Arjan Molenaar and the PyGObject contributors",
		website = "https://gitlab.gnome.org/GNOME/pygobject",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	sub_packages = { "main", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		docs = {},
	},
	sub_provides = {
		main = {},
		docs = {},
	},
	-- On other systems the host's own package stands in for this one.
	sub_compat = {
		main = {
			hints = { dnf = "python3-gobject", pacman = "python-gobject", apt = "python3-gi" },
		},
	},
	tags = { "python", "c", "library", "gobject", "introspection", "gnome" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/pygobject/" .. series .. "/pygobject-" .. version .. ".tar.gz",
				"https://ftp.gnome.org/pub/GNOME/sources/pygobject/" .. series .. "/pygobject-" .. version .. ".tar.gz",
			},
			sha256 = sha256,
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
					"zoi:@core/gobject-introspection:runtime",
					-- g-ir-scanner and g-ir-compiler, for the test
					-- libraries' typelibs
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/libffi",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@main/cairo:dev",
					"zoi:@main/python/pycairo",
					-- the documentation
					"zoi:@core/python/sphinx",
					"zoi:@core/python/sphinx-copybutton",
					"zoi:@main/python/pydata-sphinx-theme",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					-- As Arch Linux's gobject-introspection-runtime
					-- dependency: the typelibs gi loads besides GLib's own.
					"zoi:@core/gobject-introspection:runtime",
					"zoi:@core/libffi",
					"zoi:@core/python",
				},
				optional = {
					"zoi:@main/python/pycairo:cairo bindings (gi.repository.cairo)",
				},
			},
			docs = {},
		},
	},
	test = {
		required = {
			-- upstream's tests (Arch Linux's checkdepends)
			"zoi:@core/python/pytest",
			"zoi:@main/gdk-pixbuf2",
			"zoi:@main/xorg/xvfb",
			full_build_only("zoi:@main/gnome/gtk4"),
		},
	},
})

local src = "pygobject-" .. version

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Dpycairo=enabled", "-Dtests=true" })
		meson.compile("build")
		-- The documentation, as Arch Linux builds it.
		sh.run([[
			python -m sphinx -b html "$SRC/docs" docs-html
			rm -r docs-html/.doctrees
		]], { SRC = src })
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"
	if sub == "docs" then
		sh.run([[
			install -d "$ROOT/usr/share/doc/pygobject"
			cp -a docs-html "$ROOT/usr/share/doc/pygobject/html"
		]])
	else
		meson.install("build")
	end
	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "docs" then
		sh.run([[
			grep -q 'pydata-sphinx-theme' "$ROOT/usr/share/doc/pygobject/html/index.html"
		]])
		return true
	end
	-- Upstream's tests, as Arch Linux's check() (on the first build
	-- without GTK 4: its tests are skipped).
	sh.run([[
		PYTEST_ADDOPTS="-v" PYGI_TEST_VERBOSE=1 xvfb-run -a -s '-nolisten local' \
			meson test -C build --print-errorlogs
	]])
	-- The staged gi package: GLib's main loop runs a timeout, a GObject
	-- subclass emits a notify signal, Gio reads a file, and the cairo
	-- foreign struct support is built; then the header and pkg-config file.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('PyGObject') == sys.argv[1], version('PyGObject')
import gi
gi.require_version('Gio', '2.0')
from gi.repository import GLib, GObject, Gio

loop = GLib.MainLoop()
fired = []
GLib.timeout_add(10, lambda: (fired.append(1), loop.quit()) and False)
loop.run()
assert fired == [1]

class Thing(GObject.Object):
    size = GObject.Property(type=int, default=1)

seen = []
t = Thing()
t.connect('notify::size', lambda o, p: seen.append(o.props.size))
t.props.size = 7
assert seen == [7]

with open('zoi-test.txt', 'w') as f:
    f.write('zoi')
ok, data, _ = Gio.File.new_for_path('zoi-test.txt').load_contents(None)
assert ok and data == b'zoi'

import gi._gi_cairo
PY
		test -f "$ROOT/usr/include/pygobject-3.0/pygobject.h"
		pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" pygobject-3.0
	]=],
		{ VER = version }
	)
	return true
end

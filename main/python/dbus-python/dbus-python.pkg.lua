local version = ZOI.VERSION or "1.5.1"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (freedesktop.org); the hash matches Fedora's
-- sources file (sha512), and the tarball is checked against its signature
-- with the key Arch Linux lists for the git tag it builds.
local sha512 =
	"af7d3fcd4b4cfb040c393ceeab217cb530b439a0117b1ca106b4fed0a3f6ca739946b27ae75fc8c3ea6f9855e445982ce301f3dd12e77fae9174e5043f0a505f"
-- Simon McVittie, who signs the releases (listed by Arch Linux).
local signing_keys = { "DA98F25C0871C49A59EAFF2C4DE8FF2A63C7CC90" }

-- Python bindings for libdbus (firewalld, tuned, hplip, Avahi's Python
-- module, system-config-printer), built with Meson as Arch Linux's
-- python-dbus, with the PKG-INFO metadata Arch generates (so the module is
-- seen as installed by pip and importlib) and the Sphinx manual, split as
-- Arch:
--   main: the dbus package, _dbus_bindings and _dbus_glib_bindings, the
--         dbus-python.h header and pkg-config file
--   docs: the HTML manual (Arch's python-dbus-docs)
-- Upstream's tests run as in Arch Linux (most use PyGObject, a build
-- dependency for them only; it does not depend on dbus-python); test() also
-- imports the staged modules. PyGObject is optional at run time (D-Bus
-- services with the GLib main loop from PyGI).

metadata({
	name = "dbus-python",
	repo = "main/python",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Python bindings for D-Bus",
	website = "https://www.freedesktop.org/wiki/Software/DBusBindings/",
	git = "https://gitlab.freedesktop.org/dbus/dbus-python",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Simon McVittie and the dbus-python contributors",
		website = "https://gitlab.freedesktop.org/dbus/dbus-python",
	},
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
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			hints = { dnf = "python3-dbus", pacman = "python-dbus", apt = "python3-dbus" },
		},
	},
	tags = { "python", "c", "library", "dbus" },
	sources = {
		{
			url = "https://dbus.freedesktop.org/releases/dbus-python/dbus_python-" .. version .. ".tar.gz",
			sha512 = sha512,
			sig = ".asc",
			keys = signing_keys,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/dbus",
					"zoi:@core/gcc",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					-- tools/generate-pkginfo.py
					"zoi:@core/python/pyproject-metadata",
					-- The manual.
					"zoi:@core/python/sphinx",
					"zoi:@core/python/sphinx-rtd-theme",
					"zoi:@core/python/sphinxcontrib-jquery",
					-- upstream's tests
					"zoi:@main/python/pygobject",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/dbus",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/python",
				},
				optional = {
					"zoi:@main/python/pygobject:for D-Bus services with PyGI's GLib main loop",
				},
			},
			docs = {},
		},
	},
})

local src = "dbus_python-" .. version
local docs_files = { "usr/share/doc" }

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Ddoc=enabled", "-Dtests=enabled" })
		meson.compile("build")
		-- As Arch Linux: the package metadata Meson does not install.
		sh.run([[python "$SRC/tools/generate-pkginfo.py" "$VER" PKG-INFO]], { SRC = src, VER = version })
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	sh.run([[
		site="$(python -c 'import site; print(site.getsitepackages()[0])')"
		install -Dm644 -t "$ROOT$site/dbus_python.egg-info/" PKG-INFO
		rm -rf "$ROOT"/usr/share/doc/dbus-python/html/.doctrees
	]])
	if sub == "main" then
		files.remove(docs_files)
	elseif sub == "docs" then
		files.keep(docs_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (Arch Linux's check()), then the staged modules.
		main = [=[
			meson test -C build --print-errorlogs
			site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
			PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('dbus-python') == sys.argv[1], version('dbus-python')
import dbus, _dbus_bindings, dbus.mainloop.glib
assert dbus.String('zoi') == 'zoi'
PY
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" dbus-python
		]=],
		docs = [[test -s "$ROOT/usr/share/doc/dbus-python/html/index.html"]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end

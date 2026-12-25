local version = ZOI.VERSION or "1.7"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- The PyPI sdist; the hash matches Fedora's sources file (sha512,
-- python-dasbus). Upstream does not sign releases (Arch Linux builds
-- GitHub's archive of the same tag).
local sha512 = "ccf575d28d91ad96de78b8122eaf247182d22cee701859b1da83b2de2793362f164fe609187e8a9586083c55d985d95b6980b9ec291cb10d41d74dec03d8a873"

-- A D-Bus library for Python 3 on GLib's GDBus (through PyGObject), as Arch
-- Linux's python-dasbus. Orca exposes its remote-control D-Bus service with
-- it. Upstream's tests (pytest, on a private session bus) run in test() as
-- Arch Linux runs them.

metadata({
	name = "dasbus",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "DBus library in Python 3",
	website = "https://github.com/rhinstaller/dasbus",
	git = "https://github.com/rhinstaller/dasbus",
	license = "LGPL-2.1-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Vendula Poncova and the dasbus contributors",
		website = "https://github.com/rhinstaller/dasbus",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "dbus" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/d/dasbus/dasbus-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/installer",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@main/python/pygobject",
			"zoi:@core/dbus",
			"zoi:@core/python/pytest",
		},
	},
	runtime = {
		required = {
			"zoi:@core/dbus",
			"zoi:@core/glib2",
			"zoi:@core/python",
			"zoi:@main/python/pygobject",
		},
	},
})

local src = "dasbus-" .. version

function build()
	python.build(src, { skip_dependency_check = true })
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests against the staged package, then its version.
	sh.run([=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		(cd "$SRC" && PYTHONPATH="$site" dbus-run-session -- python3 -m pytest -q tests)
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('dasbus') == sys.argv[1], version('dasbus')
from dasbus.connection import SessionMessageBus
from dasbus.server.interface import dbus_interface
PY
	]=], { SRC = src, VER = version })
	return true
end

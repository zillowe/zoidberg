local version = ZOI.VERSION or "0.39.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- The PyPI source distribution; the hash matches Alpine Linux's APKBUILD
-- and Fedora's sources file (sha512). Upstream does not sign it (Arch
-- Linux builds the signed git tag).
local sha512 =
	"4bd31c4922a2eb0ed3da06d5e454dd4271bcdc1019d198a528757c26d2bb7d015040a223c90bd52bc1c95ae12e6b4a73ebd8ad4eabb16c0f2226a4d8ebe9f252"

-- Mock D-Bus objects for tests (the test suites of xdg-desktop-portal,
-- malcontent, polkit, upower and other desktop services use it), built as
-- Arch Linux's python-dbusmock. test() starts a mocked service on a
-- private session bus with the staged module.

metadata({
	name = "python-dbusmock",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "Mock D-Bus objects for tests",
	website = "https://github.com/martinpitt/python-dbusmock",
	git = "https://github.com/martinpitt/python-dbusmock",
	license = "LGPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Martin Pitt and the python-dbusmock contributors",
		website = "https://github.com/martinpitt/python-dbusmock",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-dbusmock", pacman = "python-dbusmock", apt = "python3-dbusmock" },
	},
	tags = { "python", "library", "dbus", "testing" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/p/python-dbusmock/python_dbusmock-"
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
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/installer",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/setuptools-scm",
					"zoi:@core/python/wheel",
					-- test(): a private session bus.
					"zoi:@core/dbus",
					"zoi:@main/python/dbus-python",
					"zoi:@main/python/pygobject",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glib2",
			"zoi:@core/python",
			"zoi:@main/python/dbus-python",
			"zoi:@main/python/pygobject",
		},
	},
})

local src = "python_dbusmock-" .. version

function build()
	-- As Arch Linux: setuptools-scm takes the release's version.
	sh.run([[export SETUPTOOLS_SCM_PRETEND_VERSION="$VER"; cd "$SRC" && python -m build --wheel --no-isolation]], {
		SRC = src,
		VER = version,
	})
end

function package()
	python.install(src)
	zlicense(src .. "/COPYING")
end

function test()
	-- The packaged version, and a mocked service (the upower template)
	-- started on a private session bus and queried.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		export PYTHONPATH="$site"
		python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('python-dbusmock') == sys.argv[1], version('python-dbusmock')
PY
		cat > dbusmock-test.py <<'PY'
import dbus, dbusmock, subprocess
class T(dbusmock.DBusTestCase):
    @classmethod
    def setUpClass(cls):
        cls.start_system_bus()
        cls.dbus_con = cls.get_dbus(system_bus=True)
    def test_upower(self):
        p, obj = self.spawn_server_template('upower', {'OnBattery': True}, stdout=subprocess.DEVNULL)
        try:
            props = dbus.Interface(self.dbus_con.get_object('org.freedesktop.UPower', '/org/freedesktop/UPower'),
                                   dbus.PROPERTIES_IFACE)
            assert props.Get('org.freedesktop.UPower', 'OnBattery') == True
        finally:
            p.terminate(); p.wait()
import unittest
unittest.main(argv=['dbusmock-test'])
PY
		python3 dbusmock-test.py
	]=],
		{ VER = version }
	)
	return true
end

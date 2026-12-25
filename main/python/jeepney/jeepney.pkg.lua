local version = ZOI.VERSION or "0.9.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- The PyPI sdist; the hash is PyPI's published sha256 (its JSON API).
-- PyPI sdists are not PGP-signed.
local sha256 = "cf0e9e845622b81e4a28df94c40345400256ec608d0e55bb8a3feaa9163f5732"

-- Jeepney, a pure-Python D-Bus protocol implementation, as Arch Linux's
-- python-jeepney. SecretStorage (@main/python/secretstorage) talks to the
-- Secret Service through it, for keyring and the Proton VPN app.

metadata({
	name = "jeepney",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "Low-level, pure Python DBus protocol wrapper",
	website = "https://gitlab.com/takluyver/jeepney",
	git = "https://gitlab.com/takluyver/jeepney",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Thomas Kluyver",
		website = "https://gitlab.com/takluyver/jeepney",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	compat = {
		hints = { dnf = "python3-jeepney", pacman = "python-jeepney", apt = "python3-jeepney" },
	},
	tags = { "python", "library", "dbus" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/j/jeepney/jeepney-" .. version .. ".tar.gz",
			sha256 = sha256,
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
					"zoi:@core/python/flit-core",
					"zoi:@core/python/installer",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/dbus",
			"zoi:@core/python/pytest",
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
		},
	},
})

local src = "jeepney-" .. version

function build()
	-- (flit_core 4 builds it too; the project asks for an older one.)
	python.build(src, { skip_dependency_check = true })
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests that need no async framework, then a method call
	-- to the bus daemon of a private session bus through the staged
	-- blocking connection.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		# testpath is not packaged: the one function used of it, from the
		# standard library.
		sed -i 's/^from testpath import modified_env$/import os, unittest.mock\nmodified_env = lambda env: unittest.mock.patch.dict(os.environ, env)/' \
			"$SRC/jeepney/tests/test_bus.py"
		(cd "$SRC" && PYTHONPATH="$site" python3 -m pytest -q jeepney/tests \
			--ignore=jeepney/io/tests -p no:cacheprovider)
		PYTHONPATH="$site" dbus-run-session -- python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('jeepney') == sys.argv[1], version('jeepney')
from jeepney import DBusAddress, new_method_call
from jeepney.io.blocking import open_dbus_connection
bus = DBusAddress('/org/freedesktop/DBus', bus_name='org.freedesktop.DBus',
                  interface='org.freedesktop.DBus')
with open_dbus_connection(bus='SESSION') as conn:
    reply = conn.send_and_get_reply(new_method_call(bus, 'ListNames'))
    assert 'org.freedesktop.DBus' in reply.body[0], reply.body
PY
	]=],
		{ SRC = src, VER = version }
	)
	return true
end

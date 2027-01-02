local version = ZOI.VERSION or "5.2.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- PyPI sdists are not PGP-signed. The file matches the sha256 PyPI
-- publishes.
local sha512 =
	"c0a32447cdc77fe105b133cb02b31b40ccf08c8903f9c6634efdde3404c951b3eca4421bdb4bcec7a1d7b5241303d68a142042c26d3174e00884c4247c3583ec"

-- As Arch Linux's python-dbus-fast: a wheel built with poetry-core, with the
-- Cython extensions that speed up (un)marshalling, and installed with
-- installer. The Proton VPN app talks to its services with it. The sdist has
-- no tests: test() calls a service over a private session bus.

metadata({
	name = "dbus-fast",
	repo = "main/python",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Faster D-Bus library for asyncio and GLib, without dependencies",
	website = "https://dbus-fast.readthedocs.io/",
	git = "https://github.com/Bluetooth-Devices/dbus-fast",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Tony Crisci and the Bluetooth Devices authors",
		website = "https://github.com/Bluetooth-Devices",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-dbus-fast", pacman = "python-dbus-fast", apt = "python3-dbus-fast" },
	},
	tags = { "python", "library", "dbus" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/d/dbus-fast/dbus_fast-" .. version .. ".tar.gz",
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
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/cython",
					"zoi:@core/python/installer",
					"zoi:@core/python/poetry-core",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/python",
		},
	},
	test = {
		required = {
			"zoi:@core/dbus",
		},
	},
})

local src = "dbus_fast-" .. version

function build()
	-- REQUIRE_CYTHON: fail instead of leaving the extensions out.
	sh.run([[cd "$SRC" && REQUIRE_CYTHON=1 python -m build --wheel --no-isolation]], { SRC = src })
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- The packaged version with its compiled extensions, and a method call and
	-- a property between two connections.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" dbus-run-session -- python3 -P - "$VER" <<'PY'
import asyncio, sys
from importlib.metadata import version
assert version('dbus-fast') == sys.argv[1], version('dbus-fast')
from dbus_fast import Variant
from dbus_fast._private import marshaller, unmarshaller
for m in (marshaller, unmarshaller):
    assert m.__file__.endswith('.so'), m.__file__
from dbus_fast.aio import MessageBus
from dbus_fast.annotations import DBusDict, DBusStr
from dbus_fast.service import ServiceInterface, dbus_method, dbus_property
class Example(ServiceInterface):
    @dbus_method()
    def Echo(self, what: DBusStr) -> DBusDict:
        return {'said': Variant('s', what)}
    @dbus_property()
    def Name(self) -> DBusStr:
        return 'zoidberg'
    @Name.setter
    def Name(self, value: DBusStr):
        pass
async def main():
    server = await MessageBus().connect()
    server.export('/test', Example('org.example.Test'))
    await server.request_name('org.example.Test')
    client = await MessageBus().connect()
    found = await client.introspect('org.example.Test', '/test')
    proxy = client.get_proxy_object('org.example.Test', '/test', found)
    iface = proxy.get_interface('org.example.Test')
    assert (await iface.call_echo('hello'))['said'].value == 'hello'
    assert await iface.get_name() == 'zoidberg'
asyncio.run(asyncio.wait_for(main(), 60))
PY
	]=],
		{ VER = version }
	)
	return true
end

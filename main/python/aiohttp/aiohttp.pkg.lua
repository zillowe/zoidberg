local version = ZOI.VERSION or "3.14.5"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- The PyPI sdist (with its Cython-generated C sources); the hash is PyPI's
-- published sha256 (its JSON API). PyPI sdists are not PGP-signed (Arch
-- Linux builds the git tag and regenerates them).
local sha256 = "5558a7f5a05af9ecf744af91e5baefc436f93c9333e656c27ec253f9a6bbe178"

-- aiohttp, the asyncio HTTP client and server, as Arch Linux's
-- python-aiohttp: its C extensions (HTTP parser, WebSocket mask and
-- reader) link the system llhttp (@core/llhttp, found through the
-- pkgconfig module) instead of the vendored copy (Arch's
-- AIOHTTP_USE_SYSTEM_DEPS). Proton's core library talks to Proton's API
-- with it. Upstream's test suite needs a dozen test-only modules that are
-- not packaged (proxy.py, trustme, time-machine, ...), so test() runs a
-- client against a server of the staged package and checks its C parser.

metadata({
	name = "aiohttp",
	repo = "main/python",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "HTTP client/server for asyncio",
	website = "https://docs.aiohttp.org/",
	git = "https://github.com/aio-libs/aiohttp",
	license = "Apache-2.0 AND MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The aio-libs contributors",
		website = "https://github.com/aio-libs/aiohttp",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	compat = {
		hints = { dnf = "python3-aiohttp", pacman = "python-aiohttp", apt = "python3-aiohttp" },
	},
	tags = { "python", "library", "http", "asyncio", "websocket" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/a/aiohttp/aiohttp-" .. version .. ".tar.gz",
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
					"zoi:@core/llhttp",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/installer",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
					"zoi:@main/python/pkgconfig",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/llhttp",
			"zoi:@core/python",
			"zoi:@core/python/attrs",
			"zoi:@main/python/aiohappyeyeballs",
			"zoi:@main/python/aiosignal",
			"zoi:@main/python/frozenlist",
			"zoi:@main/python/multidict",
			"zoi:@main/python/propcache",
			"zoi:@main/python/yarl",
		},
	},
	-- What the package imports: Zoi installs the test group for test(), not
	-- the runtime one.
	test = {
		required = {
			"zoi:@core/python/attrs",
			"zoi:@main/python/aiohappyeyeballs",
			"zoi:@main/python/aiosignal",
			"zoi:@main/python/frozenlist",
			"zoi:@main/python/multidict",
			"zoi:@main/python/propcache",
			"zoi:@main/python/yarl",
		},
	},
})

local src = "aiohttp-" .. version

function build()
	sh.run([[cd "$SRC" && AIOHTTP_USE_SYSTEM_DEPS=1 python -m build --wheel --no-isolation]], { SRC = src })
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE.txt")
end

function test()
	-- The staged package: its C HTTP parser links the system llhttp and is
	-- the one in use; a client fetches a page and a WebSocket echo from a
	-- local server.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		readelf -d "$site"/aiohttp/_http_parser*.so | grep -q 'libllhttp\.so'
		PYTHONPATH="$site" python3 -P - "$VER" <<'PY'
import asyncio, sys
from importlib.metadata import version
assert version('aiohttp') == sys.argv[1], version('aiohttp')
from aiohttp import web, ClientSession, WSMsgType
from aiohttp import http_parser
assert http_parser.HttpResponseParser.__module__ == 'aiohttp._http_parser'

async def hello(request):
    return web.Response(text='zoi ' + request.query.get('v', ''))

async def ws(request):
    sock = web.WebSocketResponse()
    await sock.prepare(request)
    async for msg in sock:
        await sock.send_str(msg.data.upper())
    return sock

async def main():
    app = web.Application()
    app.add_routes([web.get('/', hello), web.get('/ws', ws)])
    runner = web.AppRunner(app)
    await runner.setup()
    site = web.TCPSite(runner, '127.0.0.1', 0)
    await site.start()
    port = runner.addresses[0][1]
    async with ClientSession() as s:
        async with s.get(f'http://127.0.0.1:{port}/', params={'v': 'ok'}) as r:
            assert r.status == 200 and await r.text() == 'zoi ok'
        async with s.ws_connect(f'http://127.0.0.1:{port}/ws') as c:
            await c.send_str('vpn')
            msg = await c.receive()
            assert msg.type == WSMsgType.TEXT and msg.data == 'VPN'
    await runner.cleanup()

asyncio.run(main())
PY
	]=],
		{ VER = version }
	)
	return true
end

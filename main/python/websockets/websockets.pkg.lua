local version = ZOI.VERSION or "17.4"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- GitHub's archive of the 17.4 tag, as Arch Linux builds it: the PyPI
-- sdist leaves out the tests. Upstream signs nothing; pinned by the sha512
-- Alpine Linux's APKBUILD publishes for it.
local sha512 = "db7d9e516860d4f00aea533fa1ff991132c272d9ae0e5df402e0bc64c844dc48c79981b7dfa131c1c5101bd357e4070a4d2c4a7c42796d958ea0c6e37bc6c8db"

-- websockets, the WebSocket (RFC 6455) client and server library, built
-- as Arch Linux's python-websockets, with its C speedups and the
-- `websockets` command. yt-dlp (@main/yt-dlp) downloads live streams over
-- WebSocket with it. Upstream's tests run in test(), as Arch's check(),
-- except the trio backend's (trio is not packaged; Arch has it as an
-- optional dependency).

metadata({
	name = "websockets",
	repo = "main/python",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Python library for building WebSocket servers and clients",
	website = "https://websockets.readthedocs.io/",
	git = "https://github.com/python-websockets/websockets",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Aymeric Augustin and the websockets contributors",
		website = "https://github.com/python-websockets/websockets",
	},
	bins = { "websockets" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	compat = {
		hints = { dnf = "python3-websockets", pacman = "python-websockets", apt = "python3-websockets" },
	},
	tags = { "python", "library", "websocket", "networking" },
	sources = {
		{
			url = "https://github.com/python-websockets/websockets/archive/" .. version .. ".tar.gz",
			name = "websockets-" .. version .. ".tar.gz",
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
					"zoi:@core/python/installer",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/python/werkzeug",
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/python",
		},
		optional = {
			"zoi:@core/python/werkzeug: routing connections by URL (websockets.asyncio.router)",
		},
	},
})

local src = "websockets-" .. version

function build()
	python.build(src, { skip_dependency_check = true })
end

function package()
	python.install(src)
	zdoc(src .. "/README.rst")
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests (Arch Linux's check()) against the staged package,
	-- from a copy without the trio backend's tests; then the C speedups and
	-- a message echoed over a connection to a local server.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		ls "$site"/websockets/speedups*.so >/dev/null
		w="$(mktemp -d "$PWD/websockets-test.XXXXXX")"
		cp -r "$SRC/tests" "$w/tests"
		rm -rf "$w/tests/trio"
		(cd "$w" && PYTHONPATH="$site" python3 -P -m unittest discover -t . -s tests)
		PYTHONPATH="$site" python3 -P - "$VER" <<'PY'
import asyncio, sys
from importlib.metadata import version
assert version('websockets') == sys.argv[1], version('websockets')
from websockets.asyncio.client import connect
from websockets.asyncio.server import serve

async def echo(ws):
    async for msg in ws:
        await ws.send(msg)

async def main():
    async with serve(echo, '127.0.0.1', 0) as server:
        port = server.sockets[0].getsockname()[1]
        async with connect(f'ws://127.0.0.1:{port}') as ws:
            await ws.send('zoidberg')
            assert await ws.recv() == 'zoidberg'

asyncio.run(main())
PY
		rm -rf "$w"
	]=],
		{ SRC = src, VER = version }
	)
	return true
end

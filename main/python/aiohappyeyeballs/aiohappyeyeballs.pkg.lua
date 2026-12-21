local version = ZOI.VERSION or "2.7.1"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- The PyPI sdist; the hash is PyPI's published sha256 (its JSON API).
-- PyPI sdists are not PGP-signed (Arch Linux builds the git tag).
local sha256 = "065665c041c42a5938ed220bdcd7230f22527fbec085e1853d2402c8a3615d9d"

-- aiohappyeyeballs, Happy Eyeballs (RFC 8305) connections for asyncio
-- (aiohttp's connector), as Arch Linux's python-aiohappyeyeballs.

metadata({
	name = "aiohappyeyeballs",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "Happy Eyeballs for asyncio",
	website = "https://github.com/aio-libs/aiohappyeyeballs",
	git = "https://github.com/aio-libs/aiohappyeyeballs",
	license = "PSF-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "J. Nick Koston and the aio-libs contributors",
		website = "https://github.com/aio-libs/aiohappyeyeballs",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	compat = {
		hints = { dnf = "python3-aiohappyeyeballs", pacman = "python-aiohappyeyeballs", apt = "python3-aiohappyeyeballs" },
	},
	tags = { "python", "library", "asyncio", "network" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/a/aiohappyeyeballs/aiohappyeyeballs-"
				.. version
				.. ".tar.gz",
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
					"zoi:@core/python/installer",
					"zoi:@core/python/poetry-core",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/python/pytest",
			"zoi:@core/python/pytest-asyncio",
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
		},
	},
})

local src = "aiohappyeyeballs-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests (as Arch Linux's check()) against the staged
	-- package, then a connection to a local server through it.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		(cd "$SRC" && PYTHONPATH="$site" python3 -P -m pytest -q -p no:cacheprovider \
			--override-ini="addopts=-Wdefault" tests)
		PYTHONPATH="$site" python3 -P - "$VER" <<'PY'
import asyncio, socket, sys
from importlib.metadata import version
assert version('aiohappyeyeballs') == sys.argv[1], version('aiohappyeyeballs')
import aiohappyeyeballs
async def main():
    server = await asyncio.start_server(lambda r, w: w.close(), '127.0.0.1', 0)
    port = server.sockets[0].getsockname()[1]
    infos = await asyncio.get_running_loop().getaddrinfo('127.0.0.1', port, type=socket.SOCK_STREAM)
    sock = await aiohappyeyeballs.start_connection(infos)
    assert sock.getpeername()[1] == port
    sock.close()
    server.close()
asyncio.run(main())
PY
	]=],
		{ SRC = src, VER = version }
	)
	return true
end

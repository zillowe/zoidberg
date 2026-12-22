local version = ZOI.VERSION or "1.4.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag, as Arch Linux builds it; the hash
-- matches Arch Linux's PKGBUILD (sha512). Upstream signs nothing.
local sha512 =
	"dca12bf29b1e842fe7c8a01e302d82cbc33fd6df996ff5905d5edfed159d056e0002d13ff4e2823e03e9f262aaaaf01b0f984202cddeee2e00db522541e3f99e"

-- aiosignal, lists of asyncio callbacks (aiohttp's tracing signals), as
-- Arch Linux's python-aiosignal.

metadata({
	name = "aiosignal",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "A list of registered asynchronous callbacks",
	website = "https://github.com/aio-libs/aiosignal",
	git = "https://github.com/aio-libs/aiosignal",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The aio-libs contributors",
		website = "https://github.com/aio-libs/aiosignal",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	compat = {
		hints = { dnf = "python3-aiosignal", pacman = "python-aiosignal", apt = "python3-aiosignal" },
	},
	tags = { "python", "library", "asyncio" },
	sources = {
		{
			url = "https://github.com/aio-libs/aiosignal/archive/v" .. version .. "/aiosignal-" .. version .. ".tar.gz",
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
			"zoi:@main/python/frozenlist",
			"zoi:@core/python/pytest",
			"zoi:@core/python/pytest-asyncio",
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@main/python/frozenlist",
		},
	},
})

local src = "aiosignal-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests (as Arch Linux's check()) against the staged
	-- package, then a frozen signal sending to its callbacks.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		(cd "$SRC" && PYTHONPATH="$site" python3 -P -m pytest -q -p no:cacheprovider \
			--override-ini="addopts=" tests)
		PYTHONPATH="$site" python3 -P - "$VER" <<'PY'
import asyncio, sys
from importlib.metadata import version
assert version('aiosignal') == sys.argv[1], version('aiosignal')
from aiosignal import Signal
got = []
async def cb(x):
    got.append(x)
sig = Signal(owner=object())
sig.append(cb)
sig.freeze()
asyncio.run(sig.send(7))
assert got == [7]
PY
	]=],
		{ SRC = src, VER = version }
	)
	return true
end

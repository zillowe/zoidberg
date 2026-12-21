local version = ZOI.VERSION or "7.3.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- The PyPI sdist; the hash is PyPI's published sha256 (its JSON API).
-- PyPI sdists are not PGP-signed. (Arch Linux is at 7.1.0, from GitHub's
-- archive.)
local sha256 = "585b872616cf8b13fb406ade703174f8adc7787e947e2819ce7558cb6e56ae1c"

-- multidict, dictionaries with repeated keys (HTTP headers in aiohttp and
-- yarl's query strings), as Arch Linux's python-multidict, with its C
-- extension. Upstream's tests need pytest-codspeed, objgraph and perf,
-- which are not packaged, so test() checks the staged C implementation
-- instead.

metadata({
	name = "multidict",
	repo = "main/python",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Asyncio-based multidict implementation for Python",
	website = "https://github.com/aio-libs/multidict",
	git = "https://github.com/aio-libs/multidict",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Andrew Svetlov and the aio-libs contributors",
		website = "https://github.com/aio-libs/multidict",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	compat = {
		hints = { dnf = "python3-multidict", pacman = "python-multidict", apt = "python3-multidict" },
	},
	tags = { "python", "library", "http", "asyncio" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/m/multidict/multidict-" .. version .. ".tar.gz",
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
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/cython",
					"zoi:@core/python/installer",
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
})

local src = "multidict-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- The staged package uses its C extension; repeated keys, case-
	-- insensitive lookups and an immutable proxy behave as documented.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		ls "$site"/multidict/_multidict*.so >/dev/null
		PYTHONPATH="$site" python3 -P - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('multidict') == sys.argv[1], version('multidict')
import multidict
from multidict import MultiDict, CIMultiDict, MultiDictProxy
assert MultiDict.__module__ == 'multidict._multidict', MultiDict.__module__
d = MultiDict([('a', 1), ('b', 2), ('a', 3)])
assert d.getall('a') == [1, 3] and len(d) == 3
h = CIMultiDict({'Content-Type': 'text/plain'})
assert h['content-type'] == 'text/plain'
p = MultiDictProxy(d)
try:
    p['c'] = 4
except TypeError:
    pass
else:
    raise AssertionError('a proxy must be read-only')
PY
	]=],
		{ VER = version }
	)
	return true
end

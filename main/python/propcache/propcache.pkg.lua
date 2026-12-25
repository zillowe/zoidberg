local version = ZOI.VERSION or "0.5.4"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag, as Arch Linux builds it; the hash
-- matches Arch Linux's PKGBUILD (sha512). Upstream signs nothing.
local sha512 =
	"2256bbbc926d72a27839393f0d2c8a0513f705057a85f7496fcb7dc4850e9daa2891dfee4512548174f84efad00f23fe2fbc0d4d82b1e00348ea43d7341cccee"

-- propcache, fast cached properties (yarl's and aiohttp's), as Arch
-- Linux's python-propcache: the C extension generated with Cython by
-- upstream's in-tree build backend (which needs expandvars), with Arch
-- Linux's change dropping the backend's pin of Cython to 3.1.

metadata({
	name = "propcache",
	repo = "main/python",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Fast property caching",
	website = "https://github.com/aio-libs/propcache",
	git = "https://github.com/aio-libs/propcache",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The aio-libs contributors",
		website = "https://github.com/aio-libs/propcache",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	compat = {
		hints = { dnf = "python3-propcache", pacman = "python-propcache", apt = "python3-propcache" },
	},
	tags = { "python", "library", "cache" },
	sources = {
		{
			url = "https://github.com/aio-libs/propcache/archive/v" .. version .. "/propcache-" .. version .. ".tar.gz",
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
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
					"zoi:@main/python/expandvars",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/python/pytest",
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/python",
		},
	},
})

local src = "propcache-" .. version

function prepare()
	-- As Arch Linux: the packaged Cython instead of the pinned 3.1.
	sh.run([[sed -i 's/ ~= 3.1.0//' "$SRC/packaging/pep517_backend/_backend.py"]], { SRC = src })
end

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests (as Arch Linux's check()) against the staged
	-- package, which must have its C extension.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		ls "$site"/propcache/_helpers_c*.so >/dev/null
		(cd "$SRC" && PYTHONPATH="$site" python3 -P -m pytest -q -p no:cacheprovider \
			--override-ini="addopts=" tests)
		PYTHONPATH="$site" python3 -P - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('propcache') == sys.argv[1], version('propcache')
from propcache.api import cached_property, under_cached_property
class A:
    def __init__(self):
        self._cache = {}
        self.calls = 0
    @under_cached_property
    def value(self):
        self.calls += 1
        return 42
a = A()
assert a.value == a.value == 42 and a.calls == 1
PY
	]=],
		{ SRC = src, VER = version }
	)
	return true
end

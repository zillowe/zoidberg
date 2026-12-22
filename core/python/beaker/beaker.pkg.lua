local version = ZOI.VERSION or "1.14.1"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha256 =
	"886f52a51810703fdbc0a3e54fca40886288ff530b2070582edce72bf1945447"
-- PyPI sdists are not PGP-signed. The sha256 is the one PyPI publishes for
-- the sdist. (Arch Linux builds the git tag.)

-- As Arch Linux's python-beaker (a cache and session library; Mako's
-- caching backend): a wheel built with setuptools and installed with
-- installer. Upstream's tests need SQLAlchemy, WebTest and running
-- memcached/Redis/MongoDB servers, not all packaged; test() caches values
-- in memory and on disk with the staged module.

metadata({
	name = "beaker",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "A Session and Caching library with WSGI Middleware",
	website = "https://beaker.readthedocs.io/",
	git = "https://github.com/bbangert/beaker",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Ben Bangert, Mike Bayer, Philip Jenvey and contributors",
		website = "https://github.com/bbangert/beaker",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-beaker", pacman = "python-beaker", apt = "python3-beaker" },
	},
	tags = { "python", "library", "cache", "web" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/b/beaker/beaker-" .. version .. ".tar.gz",
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gzip",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/installer",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
		},
	},
})

local src = "beaker-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

local check = [==[
import sys, tempfile
from importlib.metadata import version
from beaker.cache import CacheManager
from beaker.util import parse_cache_config_options
d = tempfile.mkdtemp()
for kind in ('memory', 'file'):
    cm = CacheManager(**parse_cache_config_options({'cache.type': kind, 'cache.data_dir': d, 'cache.lock_dir': d}))
    c = cm.get_cache('t', expire=60)
    calls = []
    def make():
        calls.append(1)
        return 42
    assert c.get(key='k', createfunc=make) == 42 and c.get(key='k', createfunc=make) == 42
    assert len(calls) == 1, kind
assert version('beaker') == VER, version('beaker')]==]

function test()
	-- The staged module caches a value in memory and on disk (computed once).
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		export PYTHONPATH="$site${PYTHONPATH:+:$PYTHONPATH}"
		python3 -c "VER = '$VER'
$CHECK"
	]=],
		{ SRC = src, VER = version, CHECK = check }
	)
	return true
end

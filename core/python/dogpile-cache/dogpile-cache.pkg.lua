local version = ZOI.VERSION or "1.5.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha256 =
	"849c5573c9a38f155cd4173103c702b637ede0361c12e864876877d0cd125eec"
-- PyPI sdists are not PGP-signed. The sha256 is the one PyPI publishes for
-- the sdist. (Arch Linux builds the git tag.)

-- As Arch Linux's python-dogpile.cache (a caching front-end; Mako's dogpile
-- backend): a wheel built with setuptools and installed with installer.
-- Arch Linux's check() starts memcached, Redis and Valkey servers with
-- pifpaf, not packaged; test() caches a function's results with the staged
-- module's memory and file backends.

metadata({
	name = "dogpile-cache",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "A caching front-end based on the Dogpile lock",
	website = "https://dogpilecache.sqlalchemy.org/",
	git = "https://github.com/sqlalchemy/dogpile.cache",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Mike Bayer",
		website = "https://github.com/sqlalchemy/dogpile.cache",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-dogpile-cache", pacman = "python-dogpile.cache", apt = "python3-dogpile.cache" },
	},
	tags = { "python", "library", "cache" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/d/dogpile.cache/dogpile_cache-" .. version .. ".tar.gz",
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
			"zoi:@core/python/decorator",
			"zoi:@core/python/stevedore",
		},
	},
	-- What the package imports: Zoi installs the test group for test(), not
	-- the runtime one.
	test = {
		required = {
			"zoi:@core/python/decorator",
			"zoi:@core/python/stevedore",
		},
	},
})

local src = "dogpile_cache-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

local check = [==[
import os, tempfile
from importlib.metadata import version
from dogpile.cache import make_region
d = tempfile.mkdtemp()
for backend, args in (('dogpile.cache.memory', {}), ('dogpile.cache.dbm', {'filename': os.path.join(d, 'c.dbm')})):
    region = make_region().configure(backend, arguments=args)
    calls = []
    @region.cache_on_arguments()
    def square(x):
        calls.append(x)
        return x * x
    assert square(3) == 9 and square(3) == 9 and calls == [3], backend
assert version('dogpile.cache') == VER, version('dogpile.cache')]==]

function test()
	-- The staged module caches a function's result (computed once) in memory
	-- and in a DBM file.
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

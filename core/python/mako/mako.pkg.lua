local version = ZOI.VERSION or "1.4.3"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 =
	"2b35c28c64c57dc55d9ecf792b497c7834e3871b63f72daba37d730aeaaa070fe4d37b6a0ef2ab590eb978340d17b3fb9a6f02e093a600eb9cd2d9d5b9dff258"
-- PyPI sdists are not PGP-signed. The hash matches Alpine Linux's
-- APKBUILD (sha512).

-- As Arch Linux's python-mako: a wheel built from the sdist and
-- installed with installer, with Arch's optional caching backends (Beaker,
-- dogpile.cache), and upstream's tests with Arch's check dependencies
-- (Babel, Beaker, dogpile.cache, Pygments). lingua is not packaged (Arch
-- Linux lacks it too; it builds with uv), so its plugin's tests are left
-- out as Arch and Alpine Linux leave them.

metadata({
	name = "mako",
	repo = "core/python",
	version = version,
	revision = "2",
	description = "A super-fast templating language that borrows the best ideas from the existing templating languages",
	website = "https://www.makotemplates.org/",
	git = "https://github.com/sqlalchemy/mako",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Mike Bayer",
		website = "https://github.com/sqlalchemy/mako",
	},
	bins = { "mako-render" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-mako", pacman = "python-mako", apt = "python3-mako" },
	},
	tags = { "python", "library", "templates" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/M/Mako/mako-" .. version .. ".tar.gz",
			sha512 = sha512,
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
			"zoi:@core/python/markupsafe",
		},
		optional = {
			"zoi:@core/python/babel: i18n features",
			"zoi:@core/python/beaker: caching support",
			"zoi:@core/python/dogpile-cache: caching support",
			"zoi:@core/python/pygments: syntax highlighting",
		},
	},
	test = {
		required = {
			"zoi:@core/python/markupsafe",
			"zoi:@core/python/babel",
			"zoi:@core/python/beaker",
			"zoi:@core/python/dogpile-cache",
			"zoi:@core/python/pygments",
			"zoi:@core/python/pytest",
		},
	},
})

local src = "mako-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

local check = [==[
from dogpile.cache import make_region
from mako.template import Template
region = make_region().configure('dogpile.cache.memory')
assert Template('hello ${name}!').render(name='zoi') == 'hello zoi!'
for impl, args in (('beaker', {}), ('dogpile.cache', {'regions': {'r': region}, 'region': 'r'})):
    t = Template('<%page cached="True" cache_key="k"/>${n}', cache_impl=impl, cache_args=args)
    assert t.render(n=1) == '1' and t.render(n=2) == '1', impl]==]

function test()
	-- Upstream's tests against the staged package (the Beaker and
	-- dogpile.cache tests among them); then a template renders, and caches
	-- through both backends.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		cd "$SRC"
		PYTHONPATH="$site" python3 -m pytest -p no:cacheprovider --ignore test/ext/test_linguaplugin.py
		cd - >/dev/null
		PYTHONPATH="$site" python3 -c "$CHECK"
	]=],
		{ SRC = src, VER = version, CHECK = check }
	)
	return true
end

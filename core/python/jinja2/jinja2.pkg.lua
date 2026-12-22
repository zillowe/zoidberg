local version = ZOI.VERSION or "3.1.6"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "bddd5e142f1462426c57b2efafdfafdfc6b66de257668707940896feae71eabdf19e0b6e34ef49b965153baf9b1eb59bb5a97349bb287ea0921dd2a751e967ab"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256 and Gentoo's Manifest.

metadata({
	name = "jinja2",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "A very fast and expressive template engine",
	website = "https://palletsprojects.com/p/jinja/",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The jinja2 developers",
		website = "https://palletsprojects.com/p/jinja/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "template" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/j/jinja2/jinja2-" .. version .. ".tar.gz",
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
					"zoi:@core/python/flit-core",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/python/markupsafe",
		},
	},
	-- What the package imports: Zoi installs the test group for test(), not
	-- the runtime one.
	test = {
		required = {
			"zoi:@core/python/markupsafe",
		},
	},
})

local src = "jinja2-" .. version

function build()
	python.build(src, { skip_dependency_check = true })
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE.txt")
end

function test()
	-- The packaged version, and a template rendered with autoescaping, a loop
	-- and a filter.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('jinja2') == sys.argv[1], version('jinja2')
from jinja2 import Environment
env = Environment(autoescape=True)
t = env.from_string("{% for x in items %}<{{ x|upper }}>{% endfor %}{{ html }}")
out = t.render(items=["zoi", "berg"], html="<b>")
assert out == "<ZOI><BERG>&lt;b&gt;", out
PY
	]=],
		{ VER = version }
	)
	return true
end

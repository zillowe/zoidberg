local version = ZOI.VERSION or "0.8.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "215a513686c29591eb93c2a4ac9e1101ce5e29da222874723e548c173d24d616e20bf4f35fa56798ba2b9100d35d89a54d3a85a5354098085644bbe2d3c2ee06"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256.

metadata({
	name = "mdit-py-plugins",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Collection of plugins for markdown-it-py",
	website = "https://github.com/executablebooks/mdit-py-plugins",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The mdit-py-plugins developers",
		website = "https://github.com/executablebooks/mdit-py-plugins",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "markdown" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/m/mdit-py-plugins/mdit_py_plugins-" .. version .. ".tar.gz",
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
			"zoi:@core/python/markdown-it-py",
		},
	},
	-- What the package imports: Zoi installs the test group for test(), not
	-- the runtime one.
	test = {
		required = {
			"zoi:@core/python/markdown-it-py",
		},
	},
})

local src = "mdit_py_plugins-" .. version

function build()
	python.build(src, { skip_dependency_check = true })
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- The packaged version, and markdown-it-py rendering footnotes through
	-- its footnote plugin.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('mdit-py-plugins') == sys.argv[1], version('mdit-py-plugins')
from markdown_it import MarkdownIt
from mdit_py_plugins.footnote import footnote_plugin
html = MarkdownIt().use(footnote_plugin).render("Zoi[^1]\n\n[^1]: A note.\n")
assert 'class="footnote' in html and "A note." in html, html
PY
	]=],
		{ VER = version }
	)
	return true
end

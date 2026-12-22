local version = ZOI.VERSION or "5.2.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "32607af1d41a45d71bf5c9decf25369512eac33640390df9799df274887d0081b99dbc1da55d0e1dface0e89770f03c811a4cef39d35862a01941249a590a0c8"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256.

metadata({
	name = "myst-parser",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "An extended [CommonMark](https://spec.commonmark.org/) compliant parser,",
	website = "https://github.com/executablebooks/MyST-Parser",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The myst-parser developers",
		website = "https://github.com/executablebooks/MyST-Parser",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "myst-inv" },
		hints = { dnf = "python3-myst-parser", pacman = "python-myst-parser" },
	},
	tags = { "python", "library", "markdown", "sphinx" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/m/myst-parser/myst_parser-" .. version .. ".tar.gz",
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
			"zoi:@core/python/docutils",
			"zoi:@core/python/jinja2",
			"zoi:@core/python/markdown-it-py",
			"zoi:@core/python/mdit-py-plugins",
			"zoi:@core/python/pyyaml",
			"zoi:@core/python/sphinx",
		},
	},
	-- What the package imports: Zoi installs the test group for test(), not
	-- the runtime one.
	test = {
		required = {
			"zoi:@core/python/docutils",
			"zoi:@core/python/jinja2",
			"zoi:@core/python/markdown-it-py",
			"zoi:@core/python/mdit-py-plugins",
			"zoi:@core/python/pyyaml",
			"zoi:@core/python/sphinx",
		},
	},
})

local src = "myst_parser-" .. version

function build()
	python.build(src, { skip_dependency_check = true })
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- The packaged version, and MyST Markdown rendered to HTML through its
	-- docutils parser.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('myst-parser') == sys.argv[1], version('myst-parser')
from docutils.core import publish_string
from myst_parser.parsers.docutils_ import Parser
html = publish_string("# Zoi\n\nSome *berg* text.\n", parser=Parser(), writer_name="html5")
assert b"<em>berg</em>" in html, html
PY
	]=],
		{ VER = version }
	)
	return true
end

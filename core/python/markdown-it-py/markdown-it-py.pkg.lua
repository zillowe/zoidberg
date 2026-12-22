local version = ZOI.VERSION or "4.4.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "0049be6c7e513ae2e94ebcb199dee980f27865063eeee74c6e22dfbe94b1642eff83b198f59b1ca6d2fcaa02db9259d3c68c2bbd27ec92398c19e99ee32dab44"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256 and Gentoo's Manifest.

metadata({
	name = "markdown-it-py",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Python port of markdown-it. Markdown parsing, done right!",
	website = "https://github.com/executablebooks/markdown-it-py",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The markdown-it-py developers",
		website = "https://github.com/executablebooks/markdown-it-py",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "markdown-it" },
		hints = { dnf = "python3-markdown-it-py", pacman = "python-markdown-it-py" },
	},
	tags = { "python", "library", "markdown", "parser" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/m/markdown-it-py/markdown_it_py-" .. version .. ".tar.gz",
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
			"zoi:@core/python/mdurl",
		},
	},
	-- What the package imports: Zoi installs the test group for test(), not
	-- the runtime one.
	test = {
		required = {
			"zoi:@core/python/mdurl",
		},
	},
})

local src = "markdown_it_py-" .. version

function build()
	python.build(src, { skip_dependency_check = true })
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
	zlicense(src .. "/LICENSE.markdown-it")
end

function test()
	-- The packaged version, and CommonMark rendered to HTML.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('markdown-it-py') == sys.argv[1], version('markdown-it-py')
from markdown_it import MarkdownIt
html = MarkdownIt().render("# Zoi *berg*\n\n- one\n- two\n")
assert "<h1>Zoi <em>berg</em></h1>" in html, html
assert html.count("<li>") == 2
PY
	]=],
		{ VER = version }
	)
	return true
end

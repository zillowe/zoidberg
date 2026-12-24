local version = ZOI.VERSION or "2.21.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "c2d2e48556be345378004463d8f0f357b6b0652a6af0f33fa255b9f749f7ab42e4bdde0fd6870619bfe225b83d13dbb1cb891c989cf43d12a2cdaf6f89ab8279"
-- PyPI sdists are not PGP-signed. The hash matches Gentoo's Manifest.

metadata({
	name = "pygments",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Pygments is a syntax highlighting package written in Python",
	website = "https://pygments.org/",
	license = "BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The pygments developers",
		website = "https://pygments.org/",
	},
	bins = { "pygmentize" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "pygmentize" },
		hints = { dnf = "python3-pygments", pacman = "python-pygments" },
	},
	tags = { "python", "library", "syntax-highlighting" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/p/pygments/pygments-" .. version .. ".tar.gz",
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
					"zoi:@core/python/hatchling",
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

local src = "pygments-" .. version

function build()
	python.build(src, { skip_dependency_check = true })
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- The packaged version, and Python source highlighted to HTML.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('pygments') == sys.argv[1], version('pygments')
from pygments import highlight
from pygments.formatters import HtmlFormatter
from pygments.lexers import get_lexer_by_name
html = highlight("def zoi():\n    return 42\n", get_lexer_by_name("python"), HtmlFormatter())
assert '<span class="k">def</span>' in html, html
PY
	]=],
		{ VER = version }
	)
	return true
end

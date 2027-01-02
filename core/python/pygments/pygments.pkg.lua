local version = ZOI.VERSION or "2.21.1"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "9063b362c6ea25c282b9451ae3b1feedde33b0484f4c2dc290fa57318b28c38d426faa0570966a14431533f849f9261af8bfa073a5802773433aaef1a09520c4"
-- PyPI sdists are not PGP-signed. The file matches the sha256 PyPI
-- publishes.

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

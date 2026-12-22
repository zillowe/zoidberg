local version = ZOI.VERSION or "0.0.5"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- PyPI sdists are not PGP-signed. The hash is the sha256 PyPI publishes for
-- the sdist (its JSON API).
local sha256 = "40918d3e6a2b619ad424cb91e556bd3bd8865443d9f22f1dcdf79e33c8046872"

-- As Arch Linux's python-accessible-pygments: colour-blind-safe and
-- high-contrast Pygments styles (Furo's and the PyData theme's defaults), a
-- wheel built with hatchling. Upstream's tests drive a browser
-- (playwright); test() formats code with one of the styles.

metadata({
	name = "accessible-pygments",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "A collection of accessible pygments styles",
	website = "https://github.com/Quansight-Labs/accessible-pygments",
	git = "https://github.com/Quansight-Labs/accessible-pygments",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Quansight Labs",
		website = "https://labs.quansight.org/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = {
			dnf = "python3-accessible-pygments",
			pacman = "python-accessible-pygments",
			apt = "python3-accessible-pygments",
		},
	},
	tags = { "python", "library", "syntax-highlighting", "accessibility" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/a/accessible-pygments/accessible_pygments-"
				.. version
				.. ".tar.gz",
			sha256 = sha256,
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
					"zoi:@core/python/hatch-fancy-pypi-readme",
					"zoi:@core/python/hatch-vcs",
					"zoi:@core/python/hatchling",
					"zoi:@core/python/installer",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/python/pygments",
		},
	},
	test = {
		required = {
			"zoi:@core/python/pygments",
		},
	},
})

local src = "accessible_pygments-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('accessible-pygments') == sys.argv[1], version('accessible-pygments')
from pygments import highlight
from pygments.lexers import PythonLexer
from pygments.formatters import HtmlFormatter
from pygments.styles import get_style_by_name
style = get_style_by_name("a11y-high-contrast-dark")
assert style.__module__.startswith("a11y_pygments"), style
html = highlight("x = 1", PythonLexer(), HtmlFormatter(style=style))
assert "<span" in html
PY
	]=],
		{ VER = version }
	)
	return true
end

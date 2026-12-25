local version = ZOI.VERSION or "1.6.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- The PyPI sdist; the hash is PyPI's published sha256 (its JSON API).
-- PyPI sdists are not PGP-signed (Arch Linux builds the git tag).
local sha256 = "8c83a7139e97b93aa5ebdc0f46e785f7056a08a8bf201e597a6a2629d7eb11db"

-- cssselect, which translates CSS3 selectors into XPath 1.0, as Arch
-- Linux's python-cssselect. Inkscape's extensions (inkex) select SVG
-- elements with it through lxml. Upstream's tests (with lxml) run in
-- test(), as Arch Linux's check().

metadata({
	name = "cssselect",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "CSS selectors for Python",
	website = "https://cssselect.readthedocs.io/",
	git = "https://github.com/scrapy/cssselect",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Ian Bicking, Simon Sapin and the Scrapy developers",
		website = "https://github.com/scrapy/cssselect",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	compat = {
		hints = { dnf = "python3-cssselect", pacman = "python-cssselect", apt = "python3-cssselect" },
	},
	tags = { "python", "library", "css", "xpath" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/c/cssselect/cssselect-" .. version .. ".tar.gz",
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
					"zoi:@core/python/hatchling",
					"zoi:@core/python/installer",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/python/lxml",
			"zoi:@core/python/pytest",
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
		},
	},
})

local src = "cssselect-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests (Arch Linux's check()) against the staged package,
	-- then a selector matched in an SVG document through lxml.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		rm -rf upstream-tests && mkdir upstream-tests && cp -r "$SRC/tests" upstream-tests/tests
		(cd upstream-tests && PYTHONPATH="$site" python3 -P -m pytest -q -p no:cacheprovider tests)
		PYTHONPATH="$site" python3 -P - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('cssselect') == sys.argv[1], version('cssselect')
from cssselect import GenericTranslator
from lxml import etree
doc = etree.fromstring('<svg><g><rect id="a" class="x"/><circle class="x"/></g></svg>')
xpath = GenericTranslator().css_to_xpath('g > .x:first-child')
assert [e.get('id') for e in doc.xpath(xpath)] == ['a']
PY
	]=],
		{ SRC = src, VER = version }
	)
	return true
end

local version = ZOI.VERSION or "1.3.1"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "aee4ec6a6dd2e25801c66688861d0b25b68b7b916492764b3f8621dd70c33a93b364cb70d84ccac645cb7156892b90b503d6c79dedb9f656830c70a9b43549d0"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256 and Gentoo's Manifest.

metadata({
	name = "lark",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "A modern parsing library",
	website = "https://github.com/lark-parser/lark",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The lark developers",
		website = "https://github.com/lark-parser/lark",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "parser" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/l/lark/lark-" .. version .. ".tar.gz",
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
					"zoi:@core/python/setuptools",
					"zoi:@core/python/setuptools-scm",
					"zoi:@core/python/wheel",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/python/typing-extensions",
		},
	},
	-- What the package imports: Zoi installs the test group for test(), not
	-- the runtime one.
	test = {
		required = {
			"zoi:@core/python/typing-extensions",
		},
	},
})

local src = "lark-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- The packaged version, and a small grammar parsing an expression into a
	-- tree (LALR).
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('lark') == sys.argv[1], version('lark')
from lark import Lark
parser = Lark(r"""
    ?sum: product | sum "+" product -> add
    ?product: NUMBER
    %import common.NUMBER
    %ignore " "
""", start="sum", parser="lalr")
tree = parser.parse("1 + 2 + 3")
assert tree.data == "add", tree
assert [t.value for t in tree.scan_values(lambda v: True)] == ["1", "2", "3"]
PY
	]=],
		{ VER = version }
	)
	return true
end

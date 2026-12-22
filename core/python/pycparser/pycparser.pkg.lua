local version = ZOI.VERSION or "3.12"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "59ff647f5e902b275b53e9abfad84d1791832be49800ffda82115dd12d0fa780800c163cb12109e247bc6507fa9d58a585edf46e7a614e820c8d0b4335d60a06"
-- PyPI sdists are not PGP-signed. The hash matches Gentoo's Manifest, and
-- the file matches the sha256 published by PyPI.

metadata({
	name = "pycparser",
	repo = "core/python",
	version = version,
	revision = "3",
	-- Moved from @core/python-pycparser.
	replaces = { "@core/python-pycparser<=3.12" },
	description = "C parser and AST generator written in Python",
	website = "https://github.com/eliben/pycparser",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Eli Bendersky",
		website = "https://github.com/eliben/pycparser",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "c", "parser" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/p/pycparser/pycparser-" .. version .. ".tar.gz",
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
					"zoi:@core/python/wheel",
					"zoi:@core/tar",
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

local src = "pycparser-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- The packaged version, and a C function parsed into an AST.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('pycparser') == sys.argv[1], version('pycparser')
from pycparser import c_parser
ast = c_parser.CParser().parse("int add(int a, int b) { return a + b; }")
f = ast.ext[0]
assert f.decl.name == "add"
assert [p.name for p in f.decl.type.args.params] == ["a", "b"]
PY
	]=],
		{ VER = version }
	)
	return true
end

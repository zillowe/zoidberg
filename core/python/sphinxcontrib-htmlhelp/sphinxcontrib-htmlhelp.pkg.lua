local version = ZOI.VERSION or "2.1.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "9aa2650ed27712a94de6ea16954db952db9c4a0c5f509aba42e33c69ba46f7069e9ee01c09a31e531fd096882c0248cf72334404d717a9f35aafc22e3976530e"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256 and Gentoo's Manifest.

metadata({
	name = "sphinxcontrib-htmlhelp",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Sphinxcontrib-htmlhelp is a sphinx extension which renders HTML help files",
	website = "https://github.com/sphinx-doc/sphinxcontrib-htmlhelp",
	license = "BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The sphinxcontrib-htmlhelp developers",
		website = "https://github.com/sphinx-doc/sphinxcontrib-htmlhelp",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "sphinx", "documentation" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/s/sphinxcontrib-htmlhelp/sphinxcontrib_htmlhelp-" .. version .. ".tar.gz",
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
		},
	},
})

local src = "sphinxcontrib_htmlhelp-" .. version

function build()
	python.build(src, { skip_dependency_check = true })
end

function package()
	python.install(src)
	zlicense(src .. "/LICENCE.rst")
end

function test()
	-- The packaged version, and the extension installed in the sphinxcontrib
	-- namespace. Sphinx depends on it, so it may be missing here: setup() is
	-- only called when Sphinx can be imported.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('sphinxcontrib-htmlhelp') == sys.argv[1], version('sphinxcontrib-htmlhelp')
import importlib.util, os
s = importlib.util.find_spec("sphinxcontrib.htmlhelp")
assert s is not None and os.path.isfile(s.origin), s
if importlib.util.find_spec("sphinx"):
    import sphinxcontrib.htmlhelp as m
    assert callable(m.setup)
PY
	]=],
		{ VER = version }
	)
	return true
end

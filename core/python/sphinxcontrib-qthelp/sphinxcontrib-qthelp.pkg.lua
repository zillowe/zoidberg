local version = ZOI.VERSION or "2.0.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "d551559a6f0fddf61ea24ce067e28a6bb8a61dda1f62e3a2531e43c8ec8059eb819b6a37f912425832c1b0f8dc4b830614240c38abca8a04b31ebb0ded59ec4d"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256 and Gentoo's Manifest.

metadata({
	name = "sphinxcontrib-qthelp",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Sphinxcontrib-qthelp is a sphinx extension which outputs QtHelp documents",
	website = "https://github.com/sphinx-doc/sphinxcontrib-qthelp",
	license = "BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The sphinxcontrib-qthelp developers",
		website = "https://github.com/sphinx-doc/sphinxcontrib-qthelp",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "sphinx", "documentation" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/s/sphinxcontrib-qthelp/sphinxcontrib_qthelp-" .. version .. ".tar.gz",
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

local src = "sphinxcontrib_qthelp-" .. version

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
assert version('sphinxcontrib-qthelp') == sys.argv[1], version('sphinxcontrib-qthelp')
import importlib.util, os
s = importlib.util.find_spec("sphinxcontrib.qthelp")
assert s is not None and os.path.isfile(s.origin), s
if importlib.util.find_spec("sphinx"):
    import sphinxcontrib.qthelp as m
    assert callable(m.setup)
PY
	]=],
		{ VER = version }
	)
	return true
end

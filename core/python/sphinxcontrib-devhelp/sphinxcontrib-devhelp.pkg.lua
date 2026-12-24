local version = ZOI.VERSION or "2.0.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "72d0bef99f46422160e54053e2594f04a90cd5bc0d8a7ce51259e013472fb9b5102dd87a2807771455d04ceceea94df5fd77cea08e922688f70b62630087083e"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256 and Gentoo's Manifest.

metadata({
	name = "sphinxcontrib-devhelp",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Sphinxcontrib-devhelp is a sphinx extension which outputs Devhelp documents",
	website = "https://github.com/sphinx-doc/sphinxcontrib-devhelp",
	license = "BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The sphinxcontrib-devhelp developers",
		website = "https://github.com/sphinx-doc/sphinxcontrib-devhelp",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "sphinx", "documentation" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/s/sphinxcontrib-devhelp/sphinxcontrib_devhelp-" .. version .. ".tar.gz",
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

local src = "sphinxcontrib_devhelp-" .. version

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
assert version('sphinxcontrib-devhelp') == sys.argv[1], version('sphinxcontrib-devhelp')
import importlib.util, os
s = importlib.util.find_spec("sphinxcontrib.devhelp")
assert s is not None and os.path.isfile(s.origin), s
if importlib.util.find_spec("sphinx"):
    import sphinxcontrib.devhelp as m
    assert callable(m.setup)
PY
	]=],
		{ VER = version }
	)
	return true
end

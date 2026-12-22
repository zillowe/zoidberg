local version = ZOI.VERSION or "2.0.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "8fefd599e413f1e9e53fa62a0fbeafed8ac231e18805e56950d45fe9eda670051dea6a938aea5df58c8fc93f61d524a129495fc4c609fcba7653ba1511d6bc6b"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256 and Gentoo's Manifest.

metadata({
	name = "sphinxcontrib-applehelp",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Sphinxcontrib-applehelp is a Sphinx extension which outputs Apple help books",
	website = "https://github.com/sphinx-doc/sphinxcontrib-applehelp",
	license = "BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The sphinxcontrib-applehelp developers",
		website = "https://github.com/sphinx-doc/sphinxcontrib-applehelp",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "sphinx", "documentation" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/s/sphinxcontrib-applehelp/sphinxcontrib_applehelp-" .. version .. ".tar.gz",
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

local src = "sphinxcontrib_applehelp-" .. version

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
assert version('sphinxcontrib-applehelp') == sys.argv[1], version('sphinxcontrib-applehelp')
import importlib.util, os
s = importlib.util.find_spec("sphinxcontrib.applehelp")
assert s is not None and os.path.isfile(s.origin), s
if importlib.util.find_spec("sphinx"):
    import sphinxcontrib.applehelp as m
    assert callable(m.setup)
PY
	]=],
		{ VER = version }
	)
	return true
end

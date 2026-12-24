local version = ZOI.VERSION or "2.0.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "a71f8a25f1ab4b8cec9a2bf6a1fafbf19ee7211cb428b2cfa6d5e37c89d9ba4311e809621fcdaf3b94706d03334359d675eff16d4a6c2b32b4f20430a98544db"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256 and Gentoo's Manifest.

metadata({
	name = "sphinxcontrib-serializinghtml",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Sphinxcontrib-serializinghtml is a sphinx extension which outputs \"serialized\" HTML files (json and pickle)",
	website = "https://github.com/sphinx-doc/sphinxcontrib-serializinghtml",
	license = "BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The sphinxcontrib-serializinghtml developers",
		website = "https://github.com/sphinx-doc/sphinxcontrib-serializinghtml",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "sphinx", "documentation" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/s/sphinxcontrib-serializinghtml/sphinxcontrib_serializinghtml-" .. version .. ".tar.gz",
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

local src = "sphinxcontrib_serializinghtml-" .. version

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
assert version('sphinxcontrib-serializinghtml') == sys.argv[1], version('sphinxcontrib-serializinghtml')
import importlib.util, os
s = importlib.util.find_spec("sphinxcontrib.serializinghtml")
assert s is not None and os.path.isfile(s.origin), s
if importlib.util.find_spec("sphinx"):
    import sphinxcontrib.serializinghtml as m
    assert callable(m.setup)
PY
	]=],
		{ VER = version }
	)
	return true
end

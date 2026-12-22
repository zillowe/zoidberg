local version = ZOI.VERSION or "4.1"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "a686f59b973276e10bf6ece507d2c2f7ff26d46c3a4aef0884f359cb86a9b033bf0d5f1d1e22e0f7e4790dfb99be5ad7ffd8469193180b9ebe348c7ff3ed981c"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256 and Gentoo's Manifest.

metadata({
	name = "sphinxcontrib-jquery",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Extension to include jQuery on newer Sphinx releases",
	website = "https://github.com/sphinx-contrib/jquery",
	license = "0BSD AND MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The sphinxcontrib-jquery developers",
		website = "https://github.com/sphinx-contrib/jquery",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "sphinx", "documentation" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/s/sphinxcontrib-jquery/sphinxcontrib-jquery-" .. version .. ".tar.gz",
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
			"zoi:@core/python/sphinx",
		},
	},
	-- What the package imports: Zoi installs the test group for test(), not
	-- the runtime one.
	test = {
		required = {
			"zoi:@core/python/sphinx",
		},
	},
})

local src = "sphinxcontrib-jquery-" .. version

function build()
	python.build(src, { skip_dependency_check = true })
end

function package()
	python.install(src)
	zlicense(src .. "/LICENCE")
end

function test()
	-- The packaged version, its Sphinx extension, and the jQuery files it
	-- ships.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('sphinxcontrib-jquery') == sys.argv[1], version('sphinxcontrib-jquery')
import os
import sphinxcontrib.jquery as m
assert callable(m.setup)
files = [f for _, _, fs in os.walk(os.path.dirname(m.__file__)) for f in fs]
assert any(f.startswith("jquery") and f.endswith(".js") for f in files), files
PY
	]=],
		{ VER = version }
	)
	return true
end

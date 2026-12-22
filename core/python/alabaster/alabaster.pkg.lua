local version = ZOI.VERSION or "1.0.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "097755d8d5f8c818288f2bdea5ecb9217f4bbfbab238fb4e8f2e135d9a7777bb9a6056decabf709f8a255495d4269d92233bcdf73c6c9ec82e79f52d65849955"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256 and Gentoo's Manifest.

metadata({
	name = "alabaster",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Light, configurable Sphinx theme",
	website = "https://alabaster.readthedocs.io/",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The alabaster developers",
		website = "https://alabaster.readthedocs.io/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "sphinx", "theme" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/a/alabaster/alabaster-" .. version .. ".tar.gz",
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

local src = "alabaster-" .. version

function build()
	python.build(src, { skip_dependency_check = true })
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE.rst")
end

function test()
	-- The packaged version, and the theme Sphinx loads: its theme.conf,
	-- templates and static files.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('alabaster') == sys.argv[1], version('alabaster')
import os
import alabaster
assert alabaster.__version__ == sys.argv[1]
theme = os.path.join(alabaster.get_path(), "alabaster")
for f in ("theme.conf", "layout.html", "static"):
    assert os.path.exists(os.path.join(theme, f)), f
PY
	]=],
		{ VER = version }
	)
	return true
end

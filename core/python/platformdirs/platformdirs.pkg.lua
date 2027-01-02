local version = ZOI.VERSION or "4.16.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "9e0005dd8aedc585116f5792977bf383297d4396f92ed86ed530e8d16c42bb4ef3df22d4c6bd9a7254cc092223a6c647b3072d56a03dfca33a077bb65fc0b408"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256.

metadata({
	name = "platformdirs",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "A small Python package for determining appropriate platform-specific dirs, e.g. a `user data dir`",
	website = "https://github.com/tox-dev/platformdirs",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The platformdirs developers",
		website = "https://github.com/tox-dev/platformdirs",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "filesystem" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/p/platformdirs/platformdirs-" .. version .. ".tar.gz",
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
					"zoi:@core/python/hatchling",
					"zoi:@core/python/hatch-vcs",
					"zoi:@core/python/hatch-fancy-pypi-readme",
					"zoi:@core/python/python-sbom",
					"zoi:@core/python/python-sbom-backend",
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

local src = "platformdirs-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- The packaged version, and the user directories following the XDG
	-- variables.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('platformdirs') == sys.argv[1], version('platformdirs')
import os
os.environ["XDG_CONFIG_HOME"] = "/tmp/zoi-config"
os.environ["XDG_CACHE_HOME"] = "/tmp/zoi-cache"
from platformdirs import user_cache_dir, user_config_dir
assert user_config_dir("zoi") == "/tmp/zoi-config/zoi", user_config_dir("zoi")
assert user_cache_dir("zoi") == "/tmp/zoi-cache/zoi", user_cache_dir("zoi")
PY
	]=],
		{ VER = version }
	)
	return true
end

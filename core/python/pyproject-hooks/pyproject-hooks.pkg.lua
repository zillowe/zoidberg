local version = ZOI.VERSION or "1.3.3"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "02987f247af2d82729ac4814ef1a58f129496434206f65411e7dcd254a4d4d9e4d90347d70708e5e74b2a735d7995f8334fb124a8e81fcab4a10ed4c193bf29b"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256 and Gentoo's Manifest.

metadata({
	name = "pyproject-hooks",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Wrappers to call pyproject.toml-based build backend hooks",
	website = "https://github.com/pypa/pyproject-hooks",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The pyproject_hooks developers",
		website = "https://github.com/pypa/pyproject-hooks",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "packaging" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/p/pyproject_hooks/pyproject_hooks-" .. version .. ".tar.gz",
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

local src = "pyproject_hooks-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- The packaged version, and a build backend's hook called in a
	-- subprocess (an in-tree backend written by the test).
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('pyproject-hooks') == sys.argv[1], version('pyproject-hooks')
import os, tempfile
from pyproject_hooks import BuildBackendHookCaller
d = tempfile.mkdtemp()
open(os.path.join(d, "zoibackend.py"), "w").write(
    "def get_requires_for_build_wheel(config_settings=None):\n    return ['zoi-dep']\n")
caller = BuildBackendHookCaller(d, "zoibackend", backend_path=["."])
assert caller.get_requires_for_build_wheel() == ["zoi-dep"]
PY
	]=],
		{ VER = version }
	)
	return true
end

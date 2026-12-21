local version = ZOI.VERSION or "2025.10.20"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "7fd26bc607328ee62b4bc8f19eb356c2b5f3d604c4ed7ea7a345b48e452e4cb3c64db9100ed8087c00e03b0cb0bee7aa69b93cca0f1ed9fa1dc1150a63799743"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256.

metadata({
	name = "calver",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Setuptools extension for CalVer package versions",
	website = "https://github.com/di/calver",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The calver developers",
		website = "https://github.com/di/calver",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "build-tool", "version" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/c/calver/calver-" .. version .. ".tar.gz",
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

local src = "calver-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- The packaged version, and its setuptools keyword (use_calver)
	-- registered for setup() to find.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('calver') == sys.argv[1], version('calver')
from importlib.metadata import entry_points
eps = entry_points(group="distutils.setup_keywords")
assert any(ep.name == "use_calver" and ep.dist.name == "calver" for ep in eps)
import calver.integration
PY
	]=],
		{ VER = version }
	)
	return true
end

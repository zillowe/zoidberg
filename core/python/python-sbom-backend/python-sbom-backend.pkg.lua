local version = ZOI.VERSION or "0.1.2"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "0c86f7ec2a6c8228d9b33391145fff8fc00815d7d7d57841d8141fdbe5b05ab30c3e693627f93f8926330846f7a3b25632d0efbee37c325ac4b6085358c5a886"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256.

metadata({
	name = "python-sbom-backend",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Build backend adding a software bill of materials to the wheels of an existing one",
	website = "https://github.com/tox-dev/python-sbom",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The python-sbom developers",
		website = "https://github.com/tox-dev/python-sbom",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "sbom", "packaging" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/p/python-sbom-backend/python_sbom_backend-" .. version .. ".tar.gz",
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
					"zoi:@core/findutils",
					"zoi:@core/grep",
					"zoi:@core/sed",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			-- Imported by the builds that use it, which ask for 0.6 or later.
			"zoi:@core/python/python-sbom",
		},
	},
	-- What the package imports: Zoi installs the test group for test(), not
	-- the runtime one.
	test = {
		required = {
			"zoi:@core/python/python-sbom",
		},
	},
})

local src = "python_sbom_backend-" .. version

function build()
	-- Upstream builds with uv_build, which Zoidberg does not package; it is
	-- plain Python with static metadata, which flit-core builds alike. The
	-- archive dates its files 1970, which a wheel (a ZIP) cannot store.
	sh.run(
		[[
		cd "$SRC"
		sed -i -e 's/^build-backend = "uv_build"$/build-backend = "flit_core.buildapi"/' \
			-e 's/^requires = \[ *"uv-build.*$/requires = ["flit_core"]/' pyproject.toml
		grep -qx 'build-backend = "flit_core.buildapi"' pyproject.toml
		find . -type f -exec touch {} +
	]],
		{ SRC = src }
	)
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- The packaged version and the module importing.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('python-sbom-backend') == sys.argv[1], version('python-sbom-backend')
import python_sbom_backend
PY
	]=],
		{ VER = version }
	)
	return true
end

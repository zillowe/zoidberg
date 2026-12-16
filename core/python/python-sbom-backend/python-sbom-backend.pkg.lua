local version = ZOI.VERSION or "0.1.1"
local sha512 = "e01272376354e73216d56add0191c7f6a43b2181ceeeb24e322b018f700e7185606dbe6299fb606116d3cb5bef044e7e2e85382170a79be327ad57a847fa8cc4"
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
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function build()
	cmd(
		[[
		cd "python_sbom_backend-$VER"
		# Upstream builds with uv_build, which Zoidberg does not package; it
		# is plain Python with static metadata, which flit-core builds alike.
		sed -i -e 's/^build-backend = "uv_build"$/build-backend = "flit_core.buildapi"/' \
			-e 's/^requires = \[ *"uv-build.*$/requires = ["flit_core"]/' pyproject.toml
		grep -qx 'build-backend = "flit_core.buildapi"' pyproject.toml
		# The archive dates its files 1970, which a wheel (a ZIP) cannot store.
		find . -type f -exec touch {} +
		python -m build --wheel --no-isolation
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "python_sbom_backend-$VER"
		python -m installer --destdir="$ROOT" dist/*.whl
	]],
		opts
	)
	zlicense("python_sbom_backend-" .. version .. "/LICENSE")
end

function test()
	cmd(
		[[
		ls "$ROOT"/usr/lib/python3*/site-packages/python_sbom_backend-"$VER".dist-info/METADATA
		PYTHONPATH=$(echo "$ROOT"/usr/lib/python3*/site-packages) \
			python -c 'import python_sbom_backend; python_sbom_backend.hatchling'
	]],
		opts
	)
	return true
end

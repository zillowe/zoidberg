local version = ZOI.VERSION or "0.6.0"
local sha512 = "42bf337635dfaf710eaa479f657227e6e88bc567aacb0de8e1e64c02ef93098d34d1a5dfce658a2f0f5942d43899d83fd69540efb5c6b2835cf296dd43452df1"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256.

metadata({
	name = "python-sbom",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "SBOMs for Python distributions: write PEP 770 CycloneDX SBOMs into wheels",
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
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "python-sbom" },
		hints = { dnf = "python3-python-sbom" },
	},
	tags = { "python", "library", "sbom", "packaging" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/p/python-sbom/python_sbom-" .. version .. ".tar.gz",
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
					"zoi:@core/python/packageurl-python",
					"zoi:@core/python/zipremove",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/python/installer",
			"zoi:@core/python/packageurl-python",
			"zoi:@core/python/packaging",
			"zoi:@core/python/zipremove",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function build()
	cmd(
		[[
		cd "python_sbom-$VER"
		python -m build --wheel --no-isolation
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "python_sbom-$VER"
		python -m installer --destdir="$ROOT" dist/*.whl
	]],
		opts
	)
	zlicense("python_sbom-" .. version .. "/LICENSE")
end

function test()
	cmd(
		[[
		ls "$ROOT"/usr/lib/python3*/site-packages/python_sbom-"$VER".dist-info/METADATA
	]],
		opts
	)
	return true
end

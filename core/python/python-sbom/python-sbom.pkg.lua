local version = ZOI.VERSION or "0.6.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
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
	-- What the package imports: Zoi installs the test group for test(), not
	-- the runtime one.
	test = {
		required = {
			"zoi:@core/python/packaging",
		},
	},
})

local src = "python_sbom-" .. version

function build()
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
assert version('python-sbom') == sys.argv[1], version('python-sbom')
import python_sbom
PY
	]=],
		{ VER = version }
	)
	return true
end

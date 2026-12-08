local version = ZOI.VERSION or "0.5.0"
local sha512 = "75731f61b325ab757a681dfc4b28d78f998961b4f96ae0070209a7a1ac96a28e27beecedef41aed08e9538f4136dcac29a3cc5aa254af2d2ded921d7afb28951"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256.

metadata({
	name = "hatch-vcs",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Hatch plugin for versioning with your preferred VCS",
	website = "https://github.com/ofek/hatch-vcs",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The hatch-vcs developers",
		website = "https://github.com/ofek/hatch-vcs",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "build-tool", "version" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/installer",
					"zoi:@core/python/hatchling",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/python/hatchling",
			"zoi:@core/python/setuptools-scm",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://files.pythonhosted.org/packages/source/h/hatch-vcs/hatch_vcs-$VER.tar.gz" \
			-o "hatch_vcs-$VER.tar.gz"
		echo "$SHA512  hatch_vcs-$VER.tar.gz" | sha512sum -c -
		tar -xf "hatch_vcs-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "hatch_vcs-$VER"
		python -m build --wheel --no-isolation
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "hatch_vcs-$VER"
		python -m installer --destdir="$ROOT" dist/*.whl
	]],
		opts
	)
	zlicense("hatch_vcs-" .. version .. "/LICENSE.txt")
end

function test()
	cmd(
		[[
		ls "$ROOT"/usr/lib/python3*/site-packages/hatch_vcs-"$VER".dist-info/METADATA
	]],
		opts
	)
	return true
end

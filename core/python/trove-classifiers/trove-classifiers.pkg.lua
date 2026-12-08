local version = ZOI.VERSION or "2026.9.21.13"
local sha512 = "38cc0c21213a765d32ccf833d16d3056a47a1c9802b3f36ebcff392997106d1707d3dbee84b55b04b65d608c8beb7400ec3e586970b01778871be795207325d6"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256 and Gentoo's Manifest.

metadata({
	name = "trove-classifiers",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Canonical source for classifiers on PyPI (pypi.org)",
	website = "https://github.com/pypa/trove-classifiers",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The trove-classifiers developers",
		website = "https://github.com/pypa/trove-classifiers",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "trove-classifiers" },
		hints = { dnf = "python3-trove-classifiers", pacman = "python-trove-classifiers" },
	},
	tags = { "python", "library", "packaging" },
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
					"zoi:@core/python/calver",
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

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://files.pythonhosted.org/packages/source/t/trove-classifiers/trove_classifiers-$VER.tar.gz" \
			-o "trove_classifiers-$VER.tar.gz"
		echo "$SHA512  trove_classifiers-$VER.tar.gz" | sha512sum -c -
		tar -xf "trove_classifiers-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "trove_classifiers-$VER"
		python -m build --wheel --no-isolation
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "trove_classifiers-$VER"
		python -m installer --destdir="$ROOT" dist/*.whl
	]],
		opts
	)
	zlicense("trove_classifiers-" .. version .. "/LICENSE")
end

function test()
	cmd(
		[[
		ls "$ROOT"/usr/lib/python3*/site-packages/trove_classifiers-"$VER".dist-info/METADATA
	]],
		opts
	)
	return true
end

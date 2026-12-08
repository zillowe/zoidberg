local version = ZOI.VERSION or "2.10.0"
local sha512 = "869a3901d4fc12acb285c94175011ed03dc00b35ab687c67dda458cffab5666cea21bc1b4bf75ef4edeb83b8080452a1c1470248eee54bbd269614a8cab132dc"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256 and Gentoo's Manifest.

metadata({
	name = "semantic-version",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "A library implementing the 'SemVer' scheme",
	website = "https://github.com/rbarrois/python-semanticversion",
	license = "BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The semantic-version developers",
		website = "https://github.com/rbarrois/python-semanticversion",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "version" },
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
local opts = { check = true, env = { VER = version, SHA512 = sha512, TOP = "semantic_version-" .. version } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://files.pythonhosted.org/packages/source/s/semantic-version/semantic_version-$VER.tar.gz" \
			-o "semantic_version-$VER.tar.gz"
		echo "$SHA512  semantic_version-$VER.tar.gz" | sha512sum -c -
		tar -xf "semantic_version-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "$TOP"
		python -m build --wheel --no-isolation --skip-dependency-check
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "$TOP"
		python -m installer --destdir="$ROOT" dist/*.whl
	]],
		opts
	)
	zlicense("semantic_version-" .. version .. "/LICENSE")
end

function test()
	cmd(
		[[
		ls "$ROOT"/usr/lib/python3*/site-packages/semantic_version-"$VER".dist-info/METADATA
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 -c "import semantic_version"
	]],
		opts
	)
	return true
end

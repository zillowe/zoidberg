local version = ZOI.VERSION or "0.17.6"
local sha512 = "b8445aeae85fd517a7ded1772592b51358fc9a71963c5d4e9a36fb33e20e1b37ccd6bd6761b19caa370e6be2756c645cfedc02e4404f98479a4ec2792d12b6a1"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256.

metadata({
	name = "packageurl-python",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "A purl aka. Package URL parser and builder",
	website = "https://github.com/package-url/packageurl-python",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The packageurl-python developers",
		website = "https://github.com/package-url/packageurl-python",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "purl", "packaging" },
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
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://files.pythonhosted.org/packages/source/p/packageurl-python/packageurl_python-$VER.tar.gz" \
			-o "packageurl_python-$VER.tar.gz"
		echo "$SHA512  packageurl_python-$VER.tar.gz" | sha512sum -c -
		tar -xf "packageurl_python-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "packageurl_python-$VER"
		python -m build --wheel --no-isolation
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "packageurl_python-$VER"
		python -m installer --destdir="$ROOT" dist/*.whl
	]],
		opts
	)
	zlicense("packageurl_python-" .. version .. "/mit.LICENSE")
end

function test()
	cmd(
		[[
		ls "$ROOT"/usr/lib/python3*/site-packages/packageurl_python-"$VER".dist-info/METADATA
	]],
		opts
	)
	return true
end

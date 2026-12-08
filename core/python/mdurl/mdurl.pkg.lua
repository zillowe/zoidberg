local version = ZOI.VERSION or "0.1.2"
local sha512 = "9162ae2d9d4f761e03bdbba3e8720a36d87f4998f79fcf8f71a3747b0fdfd7bc4f25446f6c8002ed1bdcadebfcce0ce5efcd932fe5c9184bf1b26d3959306c23"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256.

metadata({
	name = "mdurl",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Markdown URL utilities",
	website = "https://github.com/executablebooks/mdurl",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The mdurl developers",
		website = "https://github.com/executablebooks/mdurl",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "markdown", "uri" },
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

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512, TOP = "mdurl-" .. version } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://files.pythonhosted.org/packages/source/m/mdurl/mdurl-$VER.tar.gz" \
			-o "mdurl-$VER.tar.gz"
		echo "$SHA512  mdurl-$VER.tar.gz" | sha512sum -c -
		tar -xf "mdurl-$VER.tar.gz"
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
	zlicense("mdurl-" .. version .. "/LICENSE")
end

function test()
	cmd(
		[[
		ls "$ROOT"/usr/lib/python3*/site-packages/mdurl-"$VER".dist-info/METADATA
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 -c "import mdurl"
	]],
		opts
	)
	return true
end

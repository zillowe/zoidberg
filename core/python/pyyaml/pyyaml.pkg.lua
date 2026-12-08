local version = ZOI.VERSION or "6.0.4"
local sha512 = "4fc671c8e952cc5d5bb08c3123bdeca035417c30a3bdb5b8f945d6bd48029d50ddaa48d8ff1d87307a461fc706ffe0cccc048093b65c9398fd2f5ffefee9b708"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256.
-- Built with the LibYAML bindings (yaml._yaml), as Arch Linux.

metadata({
	name = "pyyaml",
	repo = "core/python",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "YAML parser and emitter for Python",
	website = "https://pyyaml.org/",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The pyyaml developers",
		website = "https://pyyaml.org/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "yaml", "parser" },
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
					"zoi:@core/python/cython",
					"zoi:@core/libyaml",
					"zoi:@core/gcc",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/libyaml",
			"zoi:@core/glibc",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512, TOP = "pyyaml-" .. version } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://files.pythonhosted.org/packages/source/p/pyyaml/pyyaml-$VER.tar.gz" \
			-o "pyyaml-$VER.tar.gz"
		echo "$SHA512  pyyaml-$VER.tar.gz" | sha512sum -c -
		tar -xf "pyyaml-$VER.tar.gz"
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
	zlicense("pyyaml-" .. version .. "/LICENSE")
end

function test()
	cmd(
		[[
		ls "$ROOT"/usr/lib/python3*/site-packages/pyyaml-"$VER".dist-info/METADATA
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 -c "import yaml._yaml"
	]],
		opts
	)
	return true
end

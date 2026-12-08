local version = ZOI.VERSION or "1.14.0"
local sha512 = "ad91c9b8ea82e1c639e2de0d7259094b502674a42e2993ec024bc9c4d52771c74afcb7be9f94c3800823cc153a36b61e544f22879fab6722d7dfd20716696168"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256.

metadata({
	name = "setuptools-rust",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Setuptools Rust extension plugin",
	website = "https://github.com/PyO3/setuptools-rust",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The setuptools-rust developers",
		website = "https://github.com/PyO3/setuptools-rust",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "build-tool", "rust" },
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
					"zoi:@core/python/setuptools-scm",
					"zoi:@core/python/wheel",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/python/semantic-version",
			"zoi:@core/python/setuptools",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512, TOP = "setuptools_rust-" .. version } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://files.pythonhosted.org/packages/source/s/setuptools-rust/setuptools_rust-$VER.tar.gz" \
			-o "setuptools_rust-$VER.tar.gz"
		echo "$SHA512  setuptools_rust-$VER.tar.gz" | sha512sum -c -
		tar -xf "setuptools_rust-$VER.tar.gz"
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
	zlicense("setuptools_rust-" .. version .. "/LICENSE")
end

function test()
	cmd(
		[[
		ls "$ROOT"/usr/lib/python3*/site-packages/setuptools_rust-"$VER".dist-info/METADATA
	]],
		opts
	)
	return true
end

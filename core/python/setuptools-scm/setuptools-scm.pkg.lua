local version = ZOI.VERSION or "10.3.4"
local sha512 = "e78e0563aec6b9ae5b1f445cee5515c4db85d9533d720d04a68edb3d1f0399c79ccefff0338a026ca0fb4bc6d4a57d7e22074a4560c875a64ec67f0369f527a0"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256 and Gentoo's Manifest.

metadata({
	name = "setuptools-scm",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "The blessed package to manage your versions by scm tags",
	website = "https://github.com/pypa/setuptools-scm",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The setuptools-scm developers",
		website = "https://github.com/pypa/setuptools-scm",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "setuptools-scm" },
		hints = { dnf = "python3-setuptools_scm", pacman = "python-setuptools-scm" },
	},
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
					"zoi:@core/python/setuptools",
					"zoi:@core/python/typing-extensions",
					"zoi:@core/python/vcs-versioning",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/python/packaging",
			"zoi:@core/python/setuptools",
			"zoi:@core/python/vcs-versioning",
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
			"https://files.pythonhosted.org/packages/source/s/setuptools-scm/setuptools_scm-$VER.tar.gz" \
			-o "setuptools_scm-$VER.tar.gz"
		echo "$SHA512  setuptools_scm-$VER.tar.gz" | sha512sum -c -
		tar -xf "setuptools_scm-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "setuptools_scm-$VER"
		python -m build --wheel --no-isolation
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "setuptools_scm-$VER"
		python -m installer --destdir="$ROOT" dist/*.whl
	]],
		opts
	)
	zlicense("setuptools_scm-" .. version .. "/LICENSE")
end

function test()
	cmd(
		[[
		ls "$ROOT"/usr/lib/python3*/site-packages/setuptools_scm-"$VER".dist-info/METADATA
	]],
		opts
	)
	return true
end

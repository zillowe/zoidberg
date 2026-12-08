local version = ZOI.VERSION or "2.6.0"
local sha512 = "dcae42cc2daa2918096c100d17dd2a9de7f83e79db98194bbc7ed4508dc9f90ab2ac26d8164f8ae0cd0b69ef0879e12d243b479ebe15338ad4ea872d4182a0d2"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256 and Gentoo's Manifest.

metadata({
	name = "vcs-versioning",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "The blessed package to manage your versions by vcs metadata",
	website = "https://github.com/pypa/setuptools-scm",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The vcs-versioning developers",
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
		commands = { "vcs-versioning" },
		hints = { dnf = "python3-vcs-versioning", pacman = "python-vcs-versioning" },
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
					"zoi:@core/python/packaging",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/typing-extensions",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/python/packaging",
			"zoi:@core/python/setuptools",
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
			"https://files.pythonhosted.org/packages/source/v/vcs-versioning/vcs_versioning-$VER.tar.gz" \
			-o "vcs_versioning-$VER.tar.gz"
		echo "$SHA512  vcs_versioning-$VER.tar.gz" | sha512sum -c -
		tar -xf "vcs_versioning-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "vcs_versioning-$VER"
		python -m build --wheel --no-isolation
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "vcs_versioning-$VER"
		python -m installer --destdir="$ROOT" dist/*.whl
	]],
		opts
	)
	zlicense("vcs_versioning-" .. version .. "/LICENSE.txt")
end

function test()
	cmd(
		[[
		ls "$ROOT"/usr/lib/python3*/site-packages/vcs_versioning-"$VER".dist-info/METADATA
	]],
		opts
	)
	return true
end

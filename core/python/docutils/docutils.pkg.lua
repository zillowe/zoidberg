local version = ZOI.VERSION or "0.23.1"
local sha512 = "eb536cdccc72a0ee2f837baface0ed6939b1ec24525110fb09c74676493224fbdd55b129139f73cc0d32491a9a6c846ac88c087ecd9d61173cf77026e9cf1e0d"
-- PyPI sdists are not PGP-signed. The hash matches Gentoo's Manifest, and
-- the file matches the sha256 published by PyPI.

metadata({
	name = "docutils",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Docutils -- Python Documentation Utilities",
	website = "https://docutils.sourceforge.io/",
	license = "LicenseRef-Public-Domain AND BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The docutils developers",
		website = "https://docutils.sourceforge.io/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "docutils" },
		hints = { dnf = "python3-docutils", pacman = "python-docutils" },
	},
	tags = { "python", "library", "documentation" },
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
local opts = { check = true, env = { VER = version, SHA512 = sha512, TOP = "docutils-" .. version } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://files.pythonhosted.org/packages/source/d/docutils/docutils-$VER.tar.gz" \
			-o "docutils-$VER.tar.gz"
		echo "$SHA512  docutils-$VER.tar.gz" | sha512sum -c -
		tar -xf "docutils-$VER.tar.gz"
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
	zlicense("docutils-" .. version .. "/COPYING.rst")
	zlicense("docutils-" .. version .. "/licenses/BSD-2-Clause.rst")
end

function test()
	cmd(
		[[
		ls "$ROOT"/usr/lib/python3*/site-packages/docutils-"$VER".dist-info/METADATA
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 -c "import docutils"
	]],
		opts
	)
	return true
end

local version = ZOI.VERSION or "5.2.0"
local sha512 = "32607af1d41a45d71bf5c9decf25369512eac33640390df9799df274887d0081b99dbc1da55d0e1dface0e89770f03c811a4cef39d35862a01941249a590a0c8"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256.

metadata({
	name = "myst-parser",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "An extended [CommonMark](https://spec.commonmark.org/) compliant parser,",
	website = "https://github.com/executablebooks/MyST-Parser",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The myst-parser developers",
		website = "https://github.com/executablebooks/MyST-Parser",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "myst-inv" },
		hints = { dnf = "python3-myst-parser", pacman = "python-myst-parser" },
	},
	tags = { "python", "library", "markdown", "sphinx" },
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
			"zoi:@core/python/docutils",
			"zoi:@core/python/jinja2",
			"zoi:@core/python/markdown-it-py",
			"zoi:@core/python/mdit-py-plugins",
			"zoi:@core/python/pyyaml",
			"zoi:@core/python/sphinx",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512, TOP = "myst_parser-" .. version } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://files.pythonhosted.org/packages/source/m/myst-parser/myst_parser-$VER.tar.gz" \
			-o "myst_parser-$VER.tar.gz"
		echo "$SHA512  myst_parser-$VER.tar.gz" | sha512sum -c -
		tar -xf "myst_parser-$VER.tar.gz"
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
	zlicense("myst_parser-" .. version .. "/LICENSE")
end

function test()
	cmd(
		[[
		ls "$ROOT"/usr/lib/python3*/site-packages/myst_parser-"$VER".dist-info/METADATA
	]],
		opts
	)
	return true
end

local version = ZOI.VERSION or "5.1.0"
local sha512 = "cd1da145d6652f15c57a7142edc39ebf85aa0ffa972e3f7c29fd3574b42b0c0cf46e5036e3dcd9a6daea40b0d4c63f27e9df824c2d7f2844cb687f71e476fcaf"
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

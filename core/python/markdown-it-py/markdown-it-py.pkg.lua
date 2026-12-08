local version = ZOI.VERSION or "4.3.0"
local sha512 = "5ee2ccadf9233a0f9cfc35515a55be1a7cd7d1e125485ec48c170c25695edbc13de52f816609cff5f3ebee615793baeb43de88adf12938eac575aeb7e0630c5c"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256 and Gentoo's Manifest.

metadata({
	name = "markdown-it-py",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Python port of markdown-it. Markdown parsing, done right!",
	website = "https://github.com/executablebooks/markdown-it-py",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The markdown-it-py developers",
		website = "https://github.com/executablebooks/markdown-it-py",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "markdown-it" },
		hints = { dnf = "python3-markdown-it-py", pacman = "python-markdown-it-py" },
	},
	tags = { "python", "library", "markdown", "parser" },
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
			"zoi:@core/python/mdurl",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512, TOP = "markdown_it_py-" .. version } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://files.pythonhosted.org/packages/source/m/markdown-it-py/markdown_it_py-$VER.tar.gz" \
			-o "markdown_it_py-$VER.tar.gz"
		echo "$SHA512  markdown_it_py-$VER.tar.gz" | sha512sum -c -
		tar -xf "markdown_it_py-$VER.tar.gz"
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
	zlicense("markdown_it_py-" .. version .. "/LICENSE")
	zlicense("markdown_it_py-" .. version .. "/LICENSE.markdown-it")
end

function test()
	cmd(
		[[
		ls "$ROOT"/usr/lib/python3*/site-packages/markdown_it_py-"$VER".dist-info/METADATA
	]],
		opts
	)
	return true
end

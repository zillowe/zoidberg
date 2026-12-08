local version = ZOI.VERSION or "1.14.1"
local sha512 = "880aa9ba51c9da5acadfad5436d453e65231640582de27dab959f75e97a8e11a843e8a26160c45d5eff02dd45d93d2eec9abf2eda9e99d1cdf3fa83f848d822e"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256 and Gentoo's Manifest.

metadata({
	name = "shtab",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Automagic shell tab completion for Python CLI applications",
	website = "https://github.com/iterative/shtab",
	license = "MPL-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The shtab developers",
		website = "https://github.com/iterative/shtab",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "shtab" },
		hints = { dnf = "python3-shtab", pacman = "python-shtab" },
	},
	tags = { "python", "library", "completion" },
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
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512, TOP = "shtab-" .. version } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://files.pythonhosted.org/packages/source/s/shtab/shtab-$VER.tar.gz" \
			-o "shtab-$VER.tar.gz"
		echo "$SHA512  shtab-$VER.tar.gz" | sha512sum -c -
		tar -xf "shtab-$VER.tar.gz"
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
		# As Arch Linux: shtab's own completions.
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		install -d "$ROOT/usr/share/bash-completion/completions" "$ROOT/usr/share/zsh/site-functions"
		PYTHONPATH="$site" python -m shtab --print-own-completion bash > "$ROOT/usr/share/bash-completion/completions/shtab"
		PYTHONPATH="$site" python -m shtab --print-own-completion zsh > "$ROOT/usr/share/zsh/site-functions/_shtab"
	]],
		opts
	)
	zlicense("shtab-" .. version .. "/LICENCE")
end

function test()
	cmd(
		[[
		ls "$ROOT"/usr/lib/python3*/site-packages/shtab-"$VER".dist-info/METADATA
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 -c "import shtab"
	]],
		opts
	)
	return true
end

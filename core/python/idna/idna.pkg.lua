local version = ZOI.VERSION or "3.22"
local sha512 = "49d015a4e31b49fb64bee77bd4d5f5bf23acfcf5cf8c384092c42b925f9181bdfa6919eea9d4ba33d896f1d7ddeb86926ea62e5aa5fa69a9d072e9949d6dd805"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256 and Gentoo's Manifest.

metadata({
	name = "idna",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Internationalized Domain Names in Applications (IDNA)",
	website = "https://github.com/kjd/idna",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The idna developers",
		website = "https://github.com/kjd/idna",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "idna" },
		hints = { dnf = "python3-idna", pacman = "python-idna" },
	},
	tags = { "python", "library", "idn", "unicode" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/i/idna/idna-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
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
local opts = { check = true, env = { VER = version, TOP = "idna-" .. version } }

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
	zlicense("idna-" .. version .. "/LICENSE.md")
end

function test()
	cmd(
		[[
		ls "$ROOT"/usr/lib/python3*/site-packages/idna-"$VER".dist-info/METADATA
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 -c "import idna"
	]],
		opts
	)
	return true
end

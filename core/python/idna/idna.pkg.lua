local version = ZOI.VERSION or "3.21"
local sha512 = "5857b3fa6b36e4b07b67942750fc0ea08ac32a7df1d1e14a540e0e5c1f89026f8cfbfb0812ceae217a91c1ed00742441007d16be5e4b4e2a22c86d04d56920b6"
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
local opts = { check = true, env = { VER = version, SHA512 = sha512, TOP = "idna-" .. version } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://files.pythonhosted.org/packages/source/i/idna/idna-$VER.tar.gz" \
			-o "idna-$VER.tar.gz"
		echo "$SHA512  idna-$VER.tar.gz" | sha512sum -c -
		tar -xf "idna-$VER.tar.gz"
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

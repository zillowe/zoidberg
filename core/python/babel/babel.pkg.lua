local version = ZOI.VERSION or "2.19.0"
local sha512 = "65568b166b0c2e9fc61f79498ca4e3e26b6d6b959765d32560ef4c28dd8e7e1f857a4685b0c474c9352036161aa24e9b04877d18b81d858ae3bd0e97e4a516d6"
-- PyPI sdists are not PGP-signed. The hash matches Gentoo's Manifest.
-- The sdist carries the compiled CLDR locale data, which Arch Linux
-- regenerates from the CLDR release.

metadata({
	name = "babel",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Internationalization utilities",
	website = "https://babel.pocoo.org/",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The babel developers",
		website = "https://babel.pocoo.org/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "pybabel" },
		hints = { dnf = "babel", pacman = "python-babel" },
	},
	tags = { "python", "library", "i18n" },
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
					"zoi:@core/python/hatchling",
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
local opts = { check = true, env = { VER = version, SHA512 = sha512, TOP = "babel-" .. version } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://files.pythonhosted.org/packages/source/b/babel/babel-$VER.tar.gz" \
			-o "babel-$VER.tar.gz"
		echo "$SHA512  babel-$VER.tar.gz" | sha512sum -c -
		tar -xf "babel-$VER.tar.gz"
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
	zlicense("babel-" .. version .. "/LICENSE")
end

function test()
	cmd(
		[[
		ls "$ROOT"/usr/lib/python3*/site-packages/babel-"$VER".dist-info/METADATA
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 -c "import babel"
	]],
		opts
	)
	return true
end

local version = ZOI.VERSION or "25.1.0"
local sha512 = "04b930498dc707cd66009354c30185c121f2eb056534eacf290eabfe6aabf21d9f766e0d453ec6be6648380e37a7e18c632a7198375209e76995db162a698fe4"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256.

metadata({
	name = "hatch-fancy-pypi-readme",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Fancy PyPI READMEs with Hatch",
	website = "https://github.com/hynek/hatch-fancy-pypi-readme",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The hatch-fancy-pypi-readme developers",
		website = "https://github.com/hynek/hatch-fancy-pypi-readme",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "hatch-fancy-pypi-readme" },
		hints = { dnf = "python3-hatch-fancy-pypi-readme", pacman = "python-hatch-fancy-pypi-readme" },
	},
	tags = { "python", "library", "build-tool", "packaging" },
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
			"zoi:@core/python/hatchling",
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
			"https://files.pythonhosted.org/packages/source/h/hatch-fancy-pypi-readme/hatch_fancy_pypi_readme-$VER.tar.gz" \
			-o "hatch_fancy_pypi_readme-$VER.tar.gz"
		echo "$SHA512  hatch_fancy_pypi_readme-$VER.tar.gz" | sha512sum -c -
		tar -xf "hatch_fancy_pypi_readme-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "hatch_fancy_pypi_readme-$VER"
		python -m build --wheel --no-isolation
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "hatch_fancy_pypi_readme-$VER"
		python -m installer --destdir="$ROOT" dist/*.whl
	]],
		opts
	)
	zlicense("hatch_fancy_pypi_readme-" .. version .. "/LICENSE.txt")
end

function test()
	cmd(
		[[
		ls "$ROOT"/usr/lib/python3*/site-packages/hatch_fancy_pypi_readme-"$VER".dist-info/METADATA
	]],
		opts
	)
	return true
end

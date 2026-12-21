local version = ZOI.VERSION or "6.1.2"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "2aac4b3263685e73121b2f4bb2a059a8175544c71fdda0a28e26565090ced8c4e0b3e238e6aed32caa21512f228a06b4b576ec6d8335f71629800be149248d82"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256 and Gentoo's Manifest.

metadata({
	name = "jaraco.context",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Useful decorators and context managers",
	website = "https://github.com/jaraco/jaraco.context",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The jaraco.context developers",
		website = "https://github.com/jaraco/jaraco.context",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "utilities" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/j/jaraco.context/jaraco_context-" .. version .. ".tar.gz",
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
local opts = { check = true, env = { VER = version } }
local src = "jaraco_context-" .. version

function prepare()
	cmd(
		[[
		patch -d "jaraco_context-$VER" -Np1 -i "$PKGLUADIR/patches/0001-drop-coherent-licensed.patch"
	]],
		opts
	)
end

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- The packaged version, and an ExceptionTrap catching an exception.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('jaraco.context') == sys.argv[1], version('jaraco.context')
from jaraco.context import ExceptionTrap
with ExceptionTrap(ValueError) as trap:
    raise ValueError("zoi")
assert trap and trap.type is ValueError
with ExceptionTrap(ValueError) as quiet:
    pass
assert not quiet
PY
	]=],
		{ VER = version }
	)
	return true
end

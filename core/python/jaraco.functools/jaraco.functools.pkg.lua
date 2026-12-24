local version = ZOI.VERSION or "4.6.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "c35d786c3432177b403bba06b4b70a9f9c1f0432d155dd52bbba69dc79ed26b48ebc98cce95a4bbf004bd5e0e584c98b6c689ab4dc54f00d2187acf8e72dc0ea"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256 and Gentoo's Manifest.

metadata({
	name = "jaraco.functools",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Functools like those found in stdlib",
	website = "https://github.com/jaraco/jaraco.functools",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The jaraco.functools developers",
		website = "https://github.com/jaraco/jaraco.functools",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "utilities" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/j/jaraco.functools/jaraco_functools-" .. version .. ".tar.gz",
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
					"zoi:@core/patch",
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
			"zoi:@core/python/more-itertools",
		},
	},
	-- What the package imports: Zoi installs the test group for test(), not
	-- the runtime one.
	test = {
		required = {
			"zoi:@core/python/more-itertools",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }
local src = "jaraco_functools-" .. version

function prepare()
	cmd(
		[[
		patch -d "jaraco_functools-$VER" -Np1 -i "$PKGLUADIR/patches/0001-drop-coherent-licensed.patch"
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
	-- The packaged version, and functions composed and called once.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('jaraco.functools') == sys.argv[1], version('jaraco.functools')
from jaraco.functools import compose, once
assert compose(str.upper, str.strip)("  zoi ") == "ZOI"
calls = []
@once
def setup():
    calls.append(1)
    return "done"
assert setup() == setup() == "done" and calls == [1]
PY
	]=],
		{ VER = version }
	)
	return true
end

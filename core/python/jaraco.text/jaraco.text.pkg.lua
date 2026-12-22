local version = ZOI.VERSION or "4.3.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "7dd7a309515e249eb6978a0d5614bb2114610d3cb15f3cbb17659236fa67b4206d0baf9791b604eb679d1da3a15236891cef2ab749a937baf06402b68289c863"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256 and Gentoo's Manifest.

metadata({
	name = "jaraco.text",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Module for text manipulation",
	website = "https://github.com/jaraco/jaraco.text",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The jaraco.text developers",
		website = "https://github.com/jaraco/jaraco.text",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "text" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/j/jaraco.text/jaraco_text-" .. version .. ".tar.gz",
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
			"zoi:@core/python/jaraco.context",
			"zoi:@core/python/jaraco.functools",
			"zoi:@core/python/more-itertools",
		},
	},
	-- What the package imports: Zoi installs the test group for test(), not
	-- the runtime one.
	test = {
		required = {
			"zoi:@core/python/jaraco.context",
			"zoi:@core/python/jaraco.functools",
			"zoi:@core/python/more-itertools",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }
local src = "jaraco_text-" .. version

function prepare()
	cmd(
		[[
		patch -d "jaraco_text-$VER" -Np1 -i "$PKGLUADIR/patches/0001-drop-coherent-licensed.patch"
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
	-- The packaged version, and case-folded strings and text split into
	-- lines.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('jaraco.text') == sys.argv[1], version('jaraco.text')
from jaraco.text import FoldedCase, yield_lines
assert FoldedCase("Zoidberg") == "zoidberg"
assert "ZOI" in FoldedCase("the zoi package")
assert list(yield_lines("one\n\n  two\n# comment\n")) == ["one", "two"]
PY
	]=],
		{ VER = version }
	)
	return true
end

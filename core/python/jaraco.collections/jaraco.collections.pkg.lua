local version = ZOI.VERSION or "5.2.1"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "fb759a1ff684c2c1d4c23114125f9f83508f2b49701f1e7192ff0cff7db88ec933fc4d7f82bda3e311c23153056244b7d9a7b676a7e8b8831b0ee172642ff51d"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256 and Gentoo's Manifest.

metadata({
	name = "jaraco.collections",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Collection objects similar to those in stdlib by jaraco",
	website = "https://github.com/jaraco/jaraco.collections",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The jaraco.collections developers",
		website = "https://github.com/jaraco/jaraco.collections",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "data-structures" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/j/jaraco.collections/jaraco_collections-" .. version .. ".tar.gz",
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
			"zoi:@core/python/jaraco.text",
		},
	},
	-- What the package imports: Zoi installs the test group for test(), not
	-- the runtime one.
	test = {
		required = {
			"zoi:@core/python/jaraco.text",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }
local src = "jaraco_collections-" .. version

function prepare()
	cmd(
		[[
		patch -d "jaraco_collections-$VER" -Np1 -i "$PKGLUADIR/patches/0001-drop-coherent-licensed.patch"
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
	-- The packaged version, and a case-insensitive dictionary and a range map.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('jaraco.collections') == sys.argv[1], version('jaraco.collections')
from jaraco.collections import FoldedCaseKeyedDict, RangeMap
d = FoldedCaseKeyedDict()
d["Zoi"] = 1
assert d["zoi"] == 1 and "ZOI" in d
r = RangeMap({3: "low", 6: "high"})
assert (r[2], r[4]) == ("low", "high")
PY
	]=],
		{ VER = version }
	)
	return true
end

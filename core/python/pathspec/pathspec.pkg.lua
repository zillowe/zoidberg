local version = ZOI.VERSION or "1.1.1"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "e115d3828085b3fc268a14e3362f067ae38ce8317340b6e32841f05d0480cc41970dfe4ac90b05a524fa408220f40911e430ac0a468c469bd366e8a0e39e7bb6"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256 and Gentoo's Manifest.

metadata({
	name = "pathspec",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Utility library for gitignore style pattern matching of file paths",
	website = "https://github.com/cpburnz/python-pathspec",
	license = "MPL-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The pathspec developers",
		website = "https://github.com/cpburnz/python-pathspec",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "gitignore" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/p/pathspec/pathspec-" .. version .. ".tar.gz",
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

local src = "pathspec-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- The packaged version, and gitignore patterns matched, a negation
	-- included.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('pathspec') == sys.argv[1], version('pathspec')
from pathspec import GitIgnoreSpec
spec = GitIgnoreSpec.from_lines(["*.pyc", "build/", "!keep.pyc"])
assert spec.match_file("a/b.pyc")
assert spec.match_file("build/x.txt")
assert not spec.match_file("keep.pyc")
assert not spec.match_file("src/zoi.py")
PY
	]=],
		{ VER = version }
	)
	return true
end

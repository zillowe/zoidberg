local version = ZOI.VERSION or "11.2.1"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "765f8efebc11e985d261f55d9ecd45c8b318a2de0e6e584b291d15f36e1e423119d90cde27d45c0c0f0330b3904afc7f2453f66f5c8d605fd44e234406027db3"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256 and Gentoo's Manifest.

metadata({
	name = "more-itertools",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "More routines for operating on iterables, beyond itertools",
	website = "https://github.com/more-itertools/more-itertools",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The more-itertools developers",
		website = "https://github.com/more-itertools/more-itertools",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "utilities" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/m/more-itertools/more_itertools-" .. version .. ".tar.gz",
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

local src = "more_itertools-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- The packaged version, and a few of its iterator tools on known input.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('more-itertools') == sys.argv[1], version('more-itertools')
from more_itertools import chunked, windowed, unique_everseen, partition
assert list(chunked(range(5), 2)) == [[0, 1], [2, 3], [4]]
assert list(windowed([1, 2, 3, 4], 3)) == [(1, 2, 3), (2, 3, 4)]
assert "".join(unique_everseen("zoiidbergzo")) == "zoidberg"
odd, even = partition(lambda x: x % 2 == 0, range(6))
assert (list(odd), list(even)) == ([1, 3, 5], [0, 2, 4])
PY
	]=],
		{ VER = version }
	)
	return true
end

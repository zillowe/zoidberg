local version = ZOI.VERSION or "2.2.2"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "7e78b3bb7eb62be8a308fe4406b0c72170f9a057010b02a1f8f0d2b33b5d19682d8795bb573728ebe941957ec60d86edd9db57659f63a4a2d788c7176907f067"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256.

metadata({
	name = "autocommand",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "A library to create a command-line program from a function",
	website = "https://github.com/Lucretiel/autocommand",
	license = "LGPL-3.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The autocommand developers",
		website = "https://github.com/Lucretiel/autocommand",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "cli-parser" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/a/autocommand/autocommand-" .. version .. ".tar.gz",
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

local src = "autocommand-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- The packaged version, and a function turned into a command line: its
	-- positional and option arguments parsed and converted.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('autocommand') == sys.argv[1], version('autocommand')
from autocommand import autocommand

@autocommand("zoi_test")
def main(x: int, times: int = 2):
    return x * times

assert main(["3", "--times", "4"]) == 12
assert main(["5"]) == 10
PY
	]=],
		{ VER = version }
	)
	return true
end

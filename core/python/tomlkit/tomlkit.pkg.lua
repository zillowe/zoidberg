local version = ZOI.VERSION or "0.15.3"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "11d2733cb451927d11d1ae4b62628f234999b0fee73576a4650805e6aebe2aef78ccd83e972584966bd93db7325d4de148ecae77cbdfd550281998f3656aafcb"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256 and Gentoo's Manifest.

metadata({
	name = "tomlkit",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Style preserving TOML library",
	website = "https://github.com/python-poetry/tomlkit",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The tomlkit developers",
		website = "https://github.com/python-poetry/tomlkit",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "toml", "parser" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/t/tomlkit/tomlkit-" .. version .. ".tar.gz",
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
					"zoi:@core/python/poetry-core",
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

local src = "tomlkit-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- The packaged version, and a TOML document edited with its comments and
	-- layout kept.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('tomlkit') == sys.argv[1], version('tomlkit')
import tomlkit
doc = tomlkit.parse('# packages\n[zoi]\nversion = "1.36.0" # current\n')
doc["zoi"]["version"] = "1.36.1"
out = tomlkit.dumps(doc)
assert out == '# packages\n[zoi]\nversion = "1.36.1" # current\n', out
PY
	]=],
		{ VER = version }
	)
	return true
end

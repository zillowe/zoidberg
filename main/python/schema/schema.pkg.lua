local version = ZOI.VERSION or "0.7.8"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- PyPI sdists are not PGP-signed. The hash is the sha256 PyPI publishes for
-- the sdist (its JSON API).
local sha256 = "e86cc08edd6fe6e2522648f4e47e3a31920a76e82cce8937535422e310862ab5"

-- As Arch Linux's python-schema: data validation from simple Python
-- structures (hotdoc's configuration), a wheel built with setuptools.
-- Upstream's tests need pytest; test() validates data.

metadata({
	name = "schema",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "Simple data validation library",
	website = "https://github.com/keleshev/schema",
	git = "https://github.com/keleshev/schema",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Vladimir Keleshev",
		website = "https://github.com/keleshev",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = {
			dnf = "python3-schema",
			pacman = "python-schema",
			apt = "python3-schema",
		},
	},
	tags = { "python", "library", "validation" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/s/schema/schema-"
				.. version
				.. ".tar.gz",
			sha256 = sha256,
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

local src = "schema-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE-MIT")
end

function test()
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('schema') == sys.argv[1], version('schema')
from schema import Optional, Schema, SchemaError
s = Schema({"name": str, Optional("n"): int})
assert s.validate({"name": "zoi"}) == {"name": "zoi"}
try:
    s.validate({"name": 1})
except SchemaError:
    pass
else:
    raise AssertionError("not rejected")
PY
	]=],
		{ VER = version }
	)
	return true
end

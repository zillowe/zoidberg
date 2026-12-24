local version = ZOI.VERSION or "2.22.3"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "2af8e4778450807b00844161c6cb2ca3b045c64e5c3b41bff13f9e65ee8729ec73039dda70734b0c2352168ee6551b043e154953e8418ea642e2b5af8d0d8132"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256 and Gentoo's Manifest.

metadata({
	name = "fastjsonschema",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Fastest Python implementation of JSON schema",
	website = "https://github.com/horejsek/python-fastjsonschema",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The fastjsonschema developers",
		website = "https://github.com/horejsek/python-fastjsonschema",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "json", "validation" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/f/fastjsonschema/fastjsonschema-" .. version .. ".tar.gz",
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

local src = "fastjsonschema-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- The packaged version, and a JSON schema compiled to a validator that
	-- accepts a valid document and rejects an invalid one.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('fastjsonschema') == sys.argv[1], version('fastjsonschema')
import fastjsonschema
validate = fastjsonschema.compile({
    "type": "object",
    "properties": {"version": {"type": "string", "pattern": "^[0-9.]+$"}},
    "required": ["version"],
})
assert validate({"version": "1.36"}) == {"version": "1.36"}
try:
    validate({"version": "x"})
except fastjsonschema.JsonSchemaValueException:
    pass
else:
    raise AssertionError("invalid document accepted")
PY
	]=],
		{ VER = version }
	)
	return true
end

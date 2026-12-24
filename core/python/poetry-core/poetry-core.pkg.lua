local version = ZOI.VERSION or "2.5.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "a6e2b6369ef674566d43df66a23c1ce6b9c9d20ed291742845bf95e8049ca395fccc373ef25871867ebb9ae3ec54d3a33f99e49c1c2c123ce6743653c8a27b09"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256 and Gentoo's Manifest.

metadata({
	name = "poetry-core",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Poetry PEP 517 Build Backend",
	website = "https://github.com/python-poetry/poetry-core",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The poetry-core developers",
		website = "https://github.com/python-poetry/poetry-core",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "build-tool", "packaging" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/p/poetry-core/poetry_core-" .. version .. ".tar.gz",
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
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/python/fastjsonschema",
			"zoi:@core/python/lark",
			"zoi:@core/python/packaging",
		},
	},
	-- What the package imports: Zoi installs the test group for test(), not
	-- the runtime one.
	test = {
		required = {
			"zoi:@core/python/fastjsonschema",
			"zoi:@core/python/lark",
			"zoi:@core/python/packaging",
		},
	},
})

local src = "poetry_core-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- The packaged version, and its version constraints (the caret operator)
	-- allowing and refusing versions.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('poetry-core') == sys.argv[1], version('poetry-core')
from poetry.core.constraints.version import Version, parse_constraint
c = parse_constraint("^1.36")
assert c.allows(Version.parse("1.40.2"))
assert not c.allows(Version.parse("2.0.0"))
import poetry.core.masonry.api
PY
	]=],
		{ VER = version }
	)
	return true
end

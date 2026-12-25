local version = ZOI.VERSION or "1.7.3"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha256 =
	"22f854a5fcab42b5ddba8030a0e4be51ca89af0267961c8d6cfa86395586c407"
-- PyPI sdists are not PGP-signed. The sha256 is the one PyPI publishes for
-- the sdist. (Arch Linux builds the git tag.)

-- As Arch Linux's python-strictyaml (sphinx-hawkmoth's tests read their
-- cases with it): a wheel built with setuptools and installed with
-- installer; it carries its own copy of ruamel.yaml. Upstream's tests run
-- under hitchstory, not packaged; test() parses and rejects documents
-- against a schema with the staged module.

metadata({
	name = "strictyaml",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "Strict, typed YAML parser",
	website = "https://hitchdev.com/strictyaml/",
	git = "https://github.com/crdoconnor/strictyaml",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Colm O'Connor",
		website = "https://github.com/crdoconnor",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { pacman = "python-strictyaml", apt = "python3-strictyaml" },
	},
	tags = { "python", "library", "yaml" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/s/strictyaml/strictyaml-" .. version .. ".tar.gz",
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gzip",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/installer",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@main/python/python-dateutil",
		},
	},
	-- What the package imports: Zoi installs the test group for test(), not
	-- the runtime one.
	test = {
		required = {
			"zoi:@main/python/python-dateutil",
		},
	},
})

local src = "strictyaml-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE.txt")
end

local check = [==[
from importlib.metadata import version
from strictyaml import Datetime, Int, Map, Str, YAMLValidationError, load
schema = Map({'a': Int(), 'b': Str(), 'when': Datetime()})
d = load('a: 1\nb: x\nwhen: 2026-01-02\n', schema)
assert d.data['a'] == 1 and d.data['b'] == 'x' and d.data['when'].year == 2026
try:
    load('a: x\nb: y\nwhen: 2026-01-02\n', schema)
    raise SystemExit('not rejected')
except YAMLValidationError:
    pass
assert version('strictyaml') == VER, version('strictyaml')]==]

function test()
	-- The staged module parses a document against a schema and rejects one
	-- that breaks it.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		export PYTHONPATH="$site${PYTHONPATH:+:$PYTHONPATH}"
		python3 -c "VER = '$VER'
$CHECK"
	]=],
		{ SRC = src, VER = version, CHECK = check }
	)
	return true
end

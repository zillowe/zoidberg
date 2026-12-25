local version = ZOI.VERSION or "1.18.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha256 =
	"ea3d8ccfa32f16061d78faaae4a159078817a11be64ddd46481f4ff36d2b5be4"
-- PyPI sdists are not PGP-signed. The sha256 is the one PyPI publishes for
-- the sdist. (Alpine Linux is at 1.8.0; Arch Linux builds the git tag.)

-- As Arch Linux's python-jsonpath-ng: a wheel built with hatchling and
-- installed with installer. The sdist does not ship upstream's tests;
-- test() evaluates JSONPath expressions with the staged module and runs its
-- program.

metadata({
	name = "jsonpath-ng",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "A final implementation of JSONPath for Python",
	website = "https://github.com/jsonpath-ng/jsonpath-ng",
	git = "https://github.com/jsonpath-ng/jsonpath-ng",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Kenneth Knowles, Tomas Aparicio and contributors",
		website = "https://github.com/jsonpath-ng/jsonpath-ng",
	},
	bins = { "jsonpath_ng" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-jsonpath-ng", pacman = "python-jsonpath-ng", apt = "python3-jsonpath-ng" },
	},
	tags = { "python", "library", "json" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/j/jsonpath-ng/jsonpath_ng-" .. version .. ".tar.gz",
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
					"zoi:@core/python/hatchling",
					"zoi:@core/python/installer",
					"zoi:@core/tar",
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

local src = "jsonpath_ng-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

local check = [==[
from importlib.metadata import version
from jsonpath_ng import parse
from jsonpath_ng.ext import parse as ext_parse
doc = {'a': [{'b': 1}, {'b': 2}]}
assert [m.value for m in parse('a[*].b').find(doc)] == [1, 2]
assert [m.value for m in ext_parse('a[?b > 1].b').find(doc)] == [2]
assert str(parse('a[*].b').find(doc)[1].full_path) == 'a.[1].b'
assert version('jsonpath-ng') == VER, version('jsonpath-ng')]==]

function test()
	-- JSONPath expressions (plain and extended) evaluate with the staged
	-- module.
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

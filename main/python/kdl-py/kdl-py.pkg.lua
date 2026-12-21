local version = ZOI.VERSION or "1.5.2"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha256 =
	"ce9a65d6d638a8290f908fc8559fd9f91c7f3c35f5fcb338e7cc8f3eb4c49e46"
-- PyPI sdists are not PGP-signed. The sha256 is the one PyPI publishes for
-- the sdist.

-- As Arch Linux's python-kdl-py (a KDL document parser; railroad-diagrams
-- reads diagrams written in KDL with it): a wheel built with setuptools and
-- installed with installer. test() parses and prints a document with the
-- staged module.

metadata({
	name = "kdl-py",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "A parser for the KDL language",
	website = "https://github.com/tabatkins/kdlpy",
	git = "https://github.com/tabatkins/kdlpy",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Tab Atkins Jr.",
		website = "https://github.com/tabatkins",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { pacman = "python-kdl-py" },
	},
	tags = { "python", "library", "kdl", "parser" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/k/kdl-py/kdl_py-" .. version .. ".tar.gz",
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
		},
	},
})

local src = "kdl_py-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

local check = [==[
from importlib.metadata import version
import kdl
doc = kdl.parse('node 1 key="v" {\n    child\n}\n')
node = doc.nodes[0]
assert node.name == 'node' and node.args == [1] and node.props['key'] == 'v'
assert node.nodes[0].name == 'child'
assert 'child' in doc.print()
assert version('kdl-py') == VER, version('kdl-py')]==]

function test()
	-- The staged module parses a KDL document and prints it back.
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

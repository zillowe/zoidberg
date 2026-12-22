local version = ZOI.VERSION or "3.4.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- The PyPI sdist; the hash is PyPI's published sha256 (its JSON API).
-- PyPI sdists are not PGP-signed.
local sha256 = "47a024b51d0239c0dd8c8540c6c7f484be3b8fcf0b2d85c13825780d3b3f3acd"

-- Utility functions for Python class constructs, as Arch Linux's
-- python-jaraco.classes; keyring (@main/python/keyring) uses its
-- properties.

metadata({
	name = "jaraco.classes",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "Utility functions for Python class constructs",
	website = "https://github.com/jaraco/jaraco.classes",
	git = "https://github.com/jaraco/jaraco.classes",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Jason R. Coombs",
		website = "https://github.com/jaraco/jaraco.classes",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	compat = {
		hints = { dnf = "python3-jaraco-classes", pacman = "python-jaraco.classes", apt = "python3-jaraco.classes" },
	},
	tags = { "python", "library", "utilities" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/j/jaraco.classes/jaraco.classes-"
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
					"zoi:@core/python/setuptools-scm",
					"zoi:@core/python/wheel",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/python/more-itertools",
			"zoi:@core/python/pytest",
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/python/more-itertools",
		},
	},
})

local src = "jaraco.classes-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's doctests against the staged package, then a class
	-- property and a singleton.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 -m pytest -q -p no:cacheprovider --doctest-modules \
			"$site/jaraco/classes"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('jaraco.classes') == sys.argv[1], version('jaraco.classes')
from jaraco.classes.properties import classproperty
from jaraco.classes.meta import LeafClassesMeta
class A:
    @classproperty
    def name(cls):
        return cls.__name__.lower()
assert A.name == 'a'
class Base(metaclass=LeafClassesMeta):
    pass
class Leaf(Base):
    pass
assert Leaf in Base._leaf_classes
PY
	]=],
		{ VER = version }
	)
	return true
end

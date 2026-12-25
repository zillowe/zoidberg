local version = ZOI.VERSION or "5.1.4"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 =
	"73260c10c9be3a3791e195847dfd7a665497829f57d79d2321afa087c6eda7525e78864e701f42e4738f547ff87c74f9a053dbe15ecd23b7c664b125496ffa51"
-- GitHub's archive of the v5.1.4 tag; the hash matches Alpine Linux's
-- APKBUILD (sha512). Upstream signs nothing. Arch Linux builds the same tag
-- from git.

-- As Arch Linux's python-elementpath (xmlschema's XPath engine): a wheel
-- built with setuptools and installed with installer, and upstream's tests
-- with lxml (from the tree; Alpine Linux's deselected comparison tests left
-- out, as they depend on the C library's collation).

metadata({
	name = "elementpath",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "XPath 1.0/2.0/3.0/3.1 parsers and selectors for ElementTree and lxml",
	website = "https://github.com/sissaschool/elementpath",
	git = "https://github.com/sissaschool/elementpath",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Davide Brunato",
		website = "https://github.com/brunato",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-elementpath", pacman = "python-elementpath", apt = "python3-elementpath" },
	},
	tags = { "python", "library", "xml", "xpath" },
	sources = {
		{
			url = "https://github.com/sissaschool/elementpath/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "elementpath-" .. version .. ".tar.gz",
			sha512 = sha512,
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
	test = {
		required = {
			-- The tests use en_US.UTF-8.
			"zoi:@core/glibc:locales",
			"zoi:@core/python/lxml",
			"zoi:@core/python/pytest",
		},
	},
})

local src = "elementpath-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

local check = [==[
from importlib.metadata import version
from xml.etree import ElementTree
import elementpath
root = ElementTree.XML('<a><b>1</b><b>2</b></a>')
assert elementpath.select(root, 'sum(//b)') == 3
assert version('elementpath') == VER, version('elementpath')]==]

function test()
	-- Upstream's tests (from the tree; it is pure Python); then the staged
	-- module evaluates XPath.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		export PYTHONPATH="$site${PYTHONPATH:+:$PYTHONPATH}"
		cd "$SRC"
		PYTHONDONTWRITEBYTECODE=1 python3 -m pytest -p no:cacheprovider tests \
			--deselect tests/test_collations.py::CollationsTest::test_context_activation \
			-k 'not test_compare_function'
		python3 -c "VER = '$VER'
$CHECK"
	]=],
		{ SRC = src, VER = version, CHECK = check }
	)
	return true
end

local version = ZOI.VERSION or "4.3.2"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 =
	"ccc66ae8ec16075ebafce5edcf9bf20efe166d94c75732bfeb5a26e8f029a26b78b0ff6e5fc65d82220b5bada8c36d59a354d0d8c55c33097dd40fe80f8dd927"
-- GitHub's archive of the v4.3.2 tag; the hash matches Alpine Linux's
-- APKBUILD (sha512). Upstream signs nothing. Arch Linux builds the same tag
-- from git.

-- As Arch Linux's python-xmlschema (pytest's JUnit XML tests use it): a
-- wheel built with setuptools and installed with installer. Upstream's
-- tests fetch schemas from w3.org (Alpine Linux builds with network
-- access); test() validates and decodes documents with the staged module
-- offline and runs its programs.

metadata({
	name = "xmlschema",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "An XML Schema validator and decoder",
	website = "https://github.com/sissaschool/xmlschema",
	git = "https://github.com/sissaschool/xmlschema",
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
	bins = { "xmlschema-json2xml", "xmlschema-validate", "xmlschema-xml2json" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-xmlschema", pacman = "python-xmlschema", apt = "python3-xmlschema" },
	},
	tags = { "python", "library", "xml" },
	sources = {
		{
			url = "https://github.com/sissaschool/xmlschema/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "xmlschema-" .. version .. ".tar.gz",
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
			"zoi:@core/python/elementpath",
		},
	},
	-- What the package imports: Zoi installs the test group for test(), not
	-- the runtime one.
	test = {
		required = {
			"zoi:@core/python/elementpath",
		},
	},
})

local src = "xmlschema-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

local check = [==[
from importlib.metadata import version
import xmlschema
xsd = '<xs:schema xmlns:xs="http://www.w3.org/2001/XMLSchema"><xs:element name="n" type="xs:int"/></xs:schema>'
s = xmlschema.XMLSchema(xsd)
assert s.is_valid('<n>3</n>') and not s.is_valid('<n>x</n>')
assert s.to_dict('<n>3</n>') == 3
assert version('xmlschema') == VER, version('xmlschema')]==]

function test()
	-- The staged module validates and decodes a document against a schema; its
	-- validator program runs.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		export PYTHONPATH="$site${PYTHONPATH:+:$PYTHONPATH}"
		"$ROOT/usr/bin/xmlschema-validate" --help >/dev/null
		python3 -c "VER = '$VER'
$CHECK"
	]=],
		{ SRC = src, VER = version, CHECK = check }
	)
	return true
end

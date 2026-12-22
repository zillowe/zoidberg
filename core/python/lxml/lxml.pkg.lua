local version = ZOI.VERSION or "6.2.1"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "601fe29253a428cc988374db5864d0b7bc7afc401fbf4a435f8f8a4e396b4ec3e779ecd21ffff912aa78b9efe6cd6a016552d5038ca22ecbd122ecf8d64209e3"
-- Upstream does not sign releases. The hash matches Gentoo's Manifest
-- for the same GitHub archive.
-- Built from the git tag, as Arch Linux and Gentoo do: Cython generates
-- the C sources.

metadata({
	name = "lxml",
	repo = "core/python",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Lxml",
	website = "https://lxml.de/",
	license = "BSD-3-Clause AND MIT AND MIT-CMU AND GPL-2.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The lxml developers",
		website = "https://lxml.de/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "xml", "html" },
	sources = {
		{
			url = "https://github.com/lxml/lxml/archive/lxml-" .. version .. ".tar.gz",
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
					"zoi:@core/python/cython",
					"zoi:@core/libxml2",
					"zoi:@core/libxslt",
					"zoi:@core/gcc",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/libxml2",
			"zoi:@core/libxslt",
			"zoi:@core/glibc",
		},
	},
})

local src = "lxml-lxml-" .. version

function build()
	python.build(src, { skip_dependency_check = true })
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSES.txt")
	zlicense(src .. "/LICENSE.txt")
	zlicense(src .. "/doc/licenses/BSD.txt")
	zlicense(src .. "/doc/licenses/elementtree.txt")
	zlicense(src .. "/doc/licenses/GPL.txt")
end

function test()
	-- The packaged version, and the compiled bindings to libxml2 and libxslt:
	-- XML parsed and queried with XPath, then transformed with XSLT.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('lxml') == sys.argv[1], version('lxml')
from lxml import etree
doc = etree.fromstring("<pkgs><pkg name='zoi'/><pkg name='berg'/></pkgs>")
assert doc.xpath("count(//pkg)") == 2.0
xslt = etree.XSLT(etree.fromstring(
    '<xsl:stylesheet version="1.0" xmlns:xsl="http://www.w3.org/1999/XSL/Transform">'
    '<xsl:template match="/"><names><xsl:for-each select="//pkg">'
    '<n><xsl:value-of select="@name"/></n></xsl:for-each></names></xsl:template>'
    '</xsl:stylesheet>'))
out = etree.tostring(xslt(doc))
assert out == b"<names><n>zoi</n><n>berg</n></names>", out
PY
	]=],
		{ VER = version }
	)
	return true
end

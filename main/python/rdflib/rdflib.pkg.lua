local version = ZOI.VERSION or "7.6.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- PyPI sdists are not PGP-signed. The hash is the sha256 PyPI publishes for
-- the sdist (its JSON API).
local sha256 = "6c831288d5e4a5a7ece85d0ccde9877d512a3d0f02d7c06455d00d6d0ea379df"

-- As Arch Linux's python-rdflib: RDF graphs in Python (parsers, serializers,
-- SPARQL), a wheel built with poetry-core. LV2's specification
-- documentation is generated with it. The optional stores and formats
-- (Berkeley DB, orjson, html5rdf, httpx) are not packaged; lxml and
-- networkx are used when installed. Upstream's tests need pytest plugins
-- not packaged; test() parses, queries and serializes a graph.

metadata({
	name = "rdflib",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "Python library for working with RDF",
	website = "https://rdflib.readthedocs.io/",
	git = "https://github.com/RDFLib/rdflib",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The RDFLib team",
		website = "https://github.com/RDFLib",
	},
	bins = { "csv2rdf", "rdf2dot", "rdfgraphisomorphism", "rdfpipe", "rdfs2dot" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "csv2rdf" },
		hints = {
			dnf = "python3-rdflib",
			pacman = "python-rdflib",
			apt = "python3-rdflib",
		},
	},
	tags = { "python", "library", "rdf", "semantic-web" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/r/rdflib/rdflib-"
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
					"zoi:@core/python/poetry-core",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@main/python/pyparsing",
		},
	},
	-- What the package imports: Zoi installs the test group for test(), not
	-- the runtime one.
	test = {
		required = {
			"zoi:@main/python/pyparsing",
		},
	},
})

local src = "rdflib-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('rdflib') == sys.argv[1], version('rdflib')
from rdflib import Graph
g = Graph()
g.parse(data='@prefix ex: <http://example.org/> . ex:zoi ex:is ex:probe .', format="turtle")
assert len(g) == 1
rows = list(g.query('SELECT ?o WHERE { ?s <http://example.org/is> ?o }'))
assert str(rows[0][0]) == "http://example.org/probe", rows
assert "example.org/zoi" in g.serialize(format="nt")
PY
		PYTHONPATH="$site" python3 "$ROOT/usr/bin/rdfpipe" --help > /dev/null
	]=],
		{ VER = version }
	)
	return true
end

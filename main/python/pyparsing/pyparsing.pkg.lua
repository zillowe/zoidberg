local version = ZOI.VERSION or "3.3.3"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- The PyPI source distribution; the hash matches Alpine Linux's APKBUILD
-- (sha512). Upstream does not sign releases. Arch Linux builds the git
-- tag of 3.3.4, for which no source distribution hash is published.
local sha512 =
	"1c47c6a0ff3713431e606972c28964adab2439b7df687399c32f702713f77740d83730c729ef596d035a0a1582b88a3ff2fbd7cfeb48527861f5cf37b4acef69"

-- The pyparsing module (Flatpak's build runs variant-schema-compiler with
-- it), built as Arch Linux's python-pyparsing, with its optional
-- dependencies for railroad diagrams (railroad-diagrams and Jinja).
-- Upstream's tests also need Matplotlib, not packaged; test() parses with
-- the staged module and draws a grammar's railroad diagram instead.

metadata({
	name = "pyparsing",
	repo = "main/python",
	version = version,
	revision = "2",
	description = "General parsing module for Python",
	website = "https://github.com/pyparsing/pyparsing",
	git = "https://github.com/pyparsing/pyparsing",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Paul McGuire",
		website = "https://github.com/pyparsing/pyparsing",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-pyparsing", pacman = "python-pyparsing", apt = "python3-pyparsing" },
	},
	tags = { "python", "library", "parser" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/p/pyparsing/pyparsing-" .. version .. ".tar.gz",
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
					"zoi:@core/python/flit-core",
					"zoi:@core/python/installer",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
		},
		optional = {
			"zoi:@core/python/jinja2: railroad diagrams",
			"zoi:@main/python/railroad-diagrams: railroad diagrams",
		},
	},
	test = {
		required = {
			"zoi:@core/python/jinja2",
			"zoi:@main/python/railroad-diagrams",
		},
	},
})

local src = "pyparsing-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- The packaged version, a small grammar parsed, and its railroad
	-- diagram drawn as HTML with SVG.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('pyparsing') == sys.argv[1], version('pyparsing')
import pyparsing as pp
ident = pp.Word(pp.alphas + "_", pp.alphanums + "_")
decl = ident("type") + ident("name") + pp.Suppress(";")
r = decl.parse_string("guint32 size;")
assert (r.type, r.name) == ("guint32", "size"), r
from pyparsing.diagram import railroad_to_html, to_railroad
html = railroad_to_html(to_railroad(decl))
assert '<svg' in html, html[:200]
PY
	]=],
		{ VER = version }
	)
	return true
end

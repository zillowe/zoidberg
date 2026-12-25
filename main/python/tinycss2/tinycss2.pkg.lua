local version = ZOI.VERSION or "1.5.1"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- The PyPI sdist; the hash is PyPI's published sha256 (its JSON API).
-- PyPI sdists are not PGP-signed.
local sha256 = "d339d2b616ba90ccce58da8495a78f46e55d4d25f9fd71dfd526f07e7d53f957"

-- tinycss2, a low-level CSS parser (CSS Syntax Level 3), as Arch Linux's
-- python-tinycss2. Inkscape's extensions (inkex) parse style sheets with
-- it. Upstream's tests (with the CSS parsing tests they carry) run in
-- test(), as Arch Linux's check().

metadata({
	name = "tinycss2",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "A tiny CSS parser",
	website = "https://doc.courtbouillon.org/tinycss2/",
	git = "https://github.com/Kozea/tinycss2",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Simon Sapin, Guillaume Ayoub and CourtBouillon",
		website = "https://github.com/Kozea/tinycss2",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	compat = {
		hints = { dnf = "python3-tinycss2", pacman = "python-tinycss2", apt = "python3-tinycss2" },
	},
	tags = { "python", "library", "css", "parser" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/t/tinycss2/tinycss2-" .. version .. ".tar.gz",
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
					"zoi:@core/python/flit-core",
					"zoi:@core/python/installer",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@main/python/webencodings",
			"zoi:@core/python/pytest",
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@main/python/webencodings",
		},
	},
})

local src = "tinycss2-" .. version

function build()
	-- (flit_core 4 builds it too; the project asks for an older one.)
	python.build(src, { skip_dependency_check = true })
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests (Arch Linux's check()), against the staged package
	-- from a copy of the tests; then a rule parsed and serialized back.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		rm -rf upstream-tests && mkdir upstream-tests && cp -r "$SRC/tests" upstream-tests/tests
		(cd upstream-tests && PYTHONPATH="$site" python3 -P -m pytest -q -p no:cacheprovider tests)
		PYTHONPATH="$site" python3 -P - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('tinycss2') == sys.argv[1], version('tinycss2')
import tinycss2
rules = tinycss2.parse_stylesheet('path { fill: #ff0000; stroke-width: 2px }', skip_whitespace=True)
decls = tinycss2.parse_declaration_list(rules[0].content, skip_whitespace=True)
assert [d.name for d in decls] == ['fill', 'stroke-width'], decls
assert tinycss2.serialize(rules).startswith('path')
PY
	]=],
		{ SRC = src, VER = version }
	)
	return true
end

local version = ZOI.VERSION or "1.1"
local once = REQUIRE("once")
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- PyPI's sdist, as Alpine Linux downloads it; the hash matches Alpine
-- Linux's sha512sums and Fedora's sources file. Upstream signs nothing.
local sha512 =
	"af7c29591007fded99be6c38e3d0ae5a4ac32d71d26046a615918ae732cb1c1ecbf754f47ceca1a53726c3843f3ecea7af87a7362281b45ff3af495815818626"

-- The WHATWG HTML5 parser for Python, as Arch Linux's python-html5lib.
-- Qt WebEngine's build requires it (Chromium's code generators parse HTML
-- with it). setup.py needs two fixes from upstream pull requests, taken
-- from Alpine Linux (patches/): Python 3.14 removed ast.Str, and
-- setuptools 82 removed pkg_resources.
-- Not run: upstream's tests (with pytest-expect and the html5lib-tests
-- data, a second archive). Their conftest uses the py.path hook arguments
-- pytest 9 removed, so they no longer collect; Arch Linux disables its
-- check() for this, and Alpine Linux's is off too. test() parses a
-- document with the packaged module instead.

metadata({
	name = "html5lib",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "A Python HTML parser/tokenizer based on the WHATWG HTML5 spec",
	website = "https://github.com/html5lib/html5lib-python",
	git = "https://github.com/html5lib/html5lib-python",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "James Graham and the html5lib contributors",
		website = "https://github.com/html5lib/html5lib-python",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "html", "parser" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/h/html5lib/html5lib-"
				.. version
				.. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/patch",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/installer",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/six",
					"zoi:@core/python/wheel",
					"zoi:@main/python/webencodings",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/python/six",
			"zoi:@main/python/webencodings",
		},
	},
})

local src = "html5lib-" .. version

function prepare()
	once.run("prepared", function()
		sh.run([[
			for p in python-3.14 setuptools-82; do
				patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/$p.patch"
			done
		]], { SRC = src })
	end)
end

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- The packaged version, and the module parsing and serializing a
	-- document (with an unclosed element the parser has to close).
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('html5lib') == sys.argv[1], version('html5lib')
import html5lib
doc = html5lib.parse('<p>zoi<b>bold', namespaceHTMLElements=False)
assert doc.find('.//b').text == 'bold'
out = html5lib.serialize(doc, tree='etree')
assert '<b>bold</b>' in out, out
PY
	]=],
		{ VER = version }
	)
	return true
end

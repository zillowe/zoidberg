local version = ZOI.VERSION or "0.13.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- PyPI sdists are not PGP-signed. The hash is the sha256 PyPI publishes for
-- the sdist (its JSON API).
local sha256 = "103335d08567ad8468faf1425f575e3b698e9621f9323949a6c8b96d9793e80b"

-- As Arch Linux's python-sphinxext-opengraph: Open Graph metadata in Sphinx
-- HTML pages (xdg-desktop-portal's documentation uses it), a wheel built
-- with flit-core. The optional social cards need matplotlib (not
-- packaged). Upstream's tests need sphinx's test fixtures; test() builds a
-- page with the extension.

metadata({
	name = "sphinxext-opengraph",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "Sphinx extension to generate Open Graph metadata",
	website = "https://sphinxext-opengraph.readthedocs.io/",
	git = "https://github.com/sphinx-doc/sphinxext-opengraph",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Itay Ziv and the Sphinx contributors",
		website = "https://www.sphinx-doc.org/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = {
			dnf = "python3-sphinxext-opengraph",
			pacman = "python-sphinxext-opengraph",
			apt = "python3-sphinxext-opengraph",
		},
	},
	tags = { "python", "documentation", "sphinx", "extension" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/s/sphinxext-opengraph/sphinxext_opengraph-"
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
					"zoi:@core/python/flit-core",
					"zoi:@core/python/installer",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/python/sphinx",
		},
	},
	-- What the package imports: Zoi installs the test group for test(), not
	-- the runtime one.
	test = {
		required = {
			"zoi:@core/python/sphinx",
		},
	},
})

local src = "sphinxext_opengraph-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENCE.rst")
end

function test()
	-- A one-page Sphinx project built with the staged extension.
	sh.run([=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		t="$(mktemp -d)"
		printf 'project = "zoi"\nextensions = ["sphinxext.opengraph"]\nogp_site_url = "https://example.org/"\n' > "$t/conf.py"
		printf 'Probe\n=====\n\nHello.\n' > "$t/index.rst"
		PYTHONPATH="$site" python3 -m sphinx -q -b html "$t" "$t/html"
		grep -q 'property="og:title"' "$t/html/index.html"
		rm -r "$t"
	]=])
	return true
end

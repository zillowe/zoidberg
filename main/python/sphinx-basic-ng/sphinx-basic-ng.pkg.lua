local version = ZOI.VERSION or "1.0.0b2"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- PyPI sdists are not PGP-signed. The hash is the sha256 PyPI publishes for
-- the sdist (its JSON API); Arch Linux builds the signed git tag
-- (1.0.0.beta2) and publishes only a b2sum of the checkout.
local sha256 = "9ec55a47c90c8c002b5960c57492ec3021f5193cb26cebc2dc4ea226848651c9"

-- As Arch Linux's python-sphinx-basic-ng: the modernised skeleton Sphinx
-- themes build on (Furo, and others), a wheel built with setuptools and
-- installed with installer. Upstream has no tests.

metadata({
	name = "sphinx-basic-ng",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "Modernised skeleton for Sphinx themes",
	website = "https://sphinx-basic-ng.readthedocs.io/",
	git = "https://github.com/pradyunsg/sphinx-basic-ng",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Pradyun Gedam",
		website = "https://github.com/pradyunsg",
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
			dnf = "python3-sphinx-basic-ng",
			pacman = "python-sphinx-basic-ng",
			apt = "python3-sphinx-basic-ng",
		},
	},
	tags = { "python", "documentation", "sphinx", "theme" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/s/sphinx-basic-ng/sphinx_basic_ng-"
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

local src = "sphinx_basic_ng-" .. version

function build()
	-- As Arch Linux: its Sphinx pin is stricter than needed.
	python.build(src, { skip_dependency_check = true })
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- A one-page Sphinx project built with the staged theme: its skeleton,
	-- with the page's title (themes built on it add the page's text).
	sh.run([=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		t="$(mktemp -d)"
		printf 'project = "zoi"\nhtml_theme = "basic-ng"\n' > "$t/conf.py"
		printf 'Probe\n=====\n\nHello.\n' > "$t/index.rst"
		PYTHONPATH="$site" python3 -m sphinx -q -b html "$t" "$t/html"
		grep -q '<title>Probe' "$t/html/index.html"
		grep -q 'class="sb-article"' "$t/html/index.html"
		rm -r "$t"
	]=])
	return true
end

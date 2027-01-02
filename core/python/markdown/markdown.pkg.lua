local version = ZOI.VERSION or "3.11.5"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha256 =
	"83f67474e06186dd2e60ff10c324dcdb90342479a83d9d16413b39ab3e4899d8"
-- PyPI sdists are not PGP-signed. The sha256 is the one PyPI publishes
-- for the sdist (Alpine Linux and Arch Linux build the tag archive).

-- As Arch Linux's python-markdown: a wheel built from the sdist and
-- installed with installer, and upstream's tests (unittest, with PyYAML
-- and Pygments as Arch Linux runs them).

metadata({
	name = "markdown",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Python implementation of John Gruber's Markdown",
	website = "https://python-markdown.github.io/",
	git = "https://github.com/Python-Markdown/markdown",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Manfred Stienstra, Yuri Takhteyev and Waylan Limberg",
		website = "https://github.com/Python-Markdown/markdown",
	},
	bins = { "markdown_py" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-markdown", pacman = "python-markdown", apt = "python3-markdown" },
	},
	tags = { "python", "library", "markdown", "text" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/m/markdown/markdown-" .. version .. ".tar.gz",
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
		},
		optional = {
			"zoi:@core/python/pygments: code highlighting",
			"zoi:@core/python/pyyaml: YAML metadata",
		},
	},
	test = {
		required = {
			"zoi:@core/python/pygments",
			"zoi:@core/python/pyyaml",
		},
	},
})

local src = "markdown-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE.md")
end

function test()
	-- Upstream's tests against the staged package; then the staged
	-- markdown_py renders a document.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		cd "$SRC"
		PYTHONPATH="$site" python3 -m unittest discover tests
		cd - >/dev/null
		printf '# Zoi\n\n*Parlex*\n' | PYTHONPATH="$site" "$ROOT/usr/bin/markdown_py" | grep -qF '<em>Parlex</em>'
	]=],
		{ SRC = src, VER = version }
	)
	return true
end

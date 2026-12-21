local version = ZOI.VERSION or "9.2.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "12f0339ca56893e2eb66c18816cb38e52eb5631053ce45693b8d9ee03e9d1249bf3a19c92cb3b4c3826615338582445600721755a2c449d85c78905073d7e14e"
-- Upstream does not sign releases. The hash matches Gentoo's Manifest
-- for the same GitHub archive.
-- Built from the git tag, as Arch Linux and Gentoo do.

metadata({
	name = "sphinx",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Python documentation generator",
	website = "https://www.sphinx-doc.org/",
	license = "BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The sphinx developers",
		website = "https://www.sphinx-doc.org/",
	},
	bins = { "sphinx-apidoc", "sphinx-autogen", "sphinx-build", "sphinx-quickstart" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "sphinx-build" },
		hints = { dnf = "python3-sphinx", pacman = "python-sphinx" },
	},
	tags = { "python", "cli", "documentation", "sphinx" },
	sources = {
		{
			url = "https://github.com/sphinx-doc/sphinx/archive/v" .. version .. ".tar.gz",
			name = "sphinx-" .. version .. ".tar.gz",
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
					"zoi:@core/python/flit-core",
					"zoi:@core/python/alabaster",
					"zoi:@core/python/babel",
					"zoi:@core/python/docutils",
					"zoi:@core/python/imagesize",
					"zoi:@core/python/jinja2",
					"zoi:@core/python/packaging",
					"zoi:@core/python/pygments",
					"zoi:@core/python/requests",
					"zoi:@core/python/roman-numerals",
					"zoi:@core/python/snowballstemmer",
					"zoi:@core/python/sphinxcontrib-applehelp",
					"zoi:@core/python/sphinxcontrib-devhelp",
					"zoi:@core/python/sphinxcontrib-htmlhelp",
					"zoi:@core/python/sphinxcontrib-jsmath",
					"zoi:@core/python/sphinxcontrib-qthelp",
					"zoi:@core/python/sphinxcontrib-serializinghtml",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/python/alabaster",
			"zoi:@core/python/babel",
			"zoi:@core/python/docutils",
			"zoi:@core/python/imagesize",
			"zoi:@core/python/jinja2",
			"zoi:@core/python/packaging",
			"zoi:@core/python/pygments",
			"zoi:@core/python/requests",
			"zoi:@core/python/roman-numerals",
			"zoi:@core/python/snowballstemmer",
			"zoi:@core/python/sphinxcontrib-applehelp",
			"zoi:@core/python/sphinxcontrib-devhelp",
			"zoi:@core/python/sphinxcontrib-htmlhelp",
			"zoi:@core/python/sphinxcontrib-jsmath",
			"zoi:@core/python/sphinxcontrib-qthelp",
			"zoi:@core/python/sphinxcontrib-serializinghtml",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, TOP = "sphinx-" .. version } }
local src = "sphinx-" .. version

function prepare()
	cmd(
		[[
		# As Gentoo: no network access while building the man pages.
		sed -i -e 's:^intersphinx_mapping:disabled_&:' "$TOP/doc/conf.py"
	]],
		opts
	)
end

function build()
	python.build(src, { skip_dependency_check = true })
	-- The man pages, as Arch Linux builds them, with the new Sphinx.
	sh.run(
		[[
		cd "$SRC"
		mkdir -p tempinstall
		python -m zipfile -e dist/*.whl tempinstall
		PYTHONPATH="$PWD/tempinstall" python -m sphinx -M man doc doc/_build
	]],
		{ SRC = src }
	)
end

function package()
	python.install(src)
	sh.run([[install -D -m644 -t "$ROOT/usr/share/man/man1" "$SRC"/doc/_build/man/sphinx-*.1]], { SRC = src })
	zlicense(src .. "/LICENSE.rst")
end

function test()
	-- The packaged version, its man pages, and a small project built to HTML.
	sh.run(
		[=[
		test -f "$ROOT/usr/share/man/man1/sphinx-build.1"
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('sphinx') == sys.argv[1], version('sphinx')
import os, tempfile
from sphinx.cmd.build import build_main
d = tempfile.mkdtemp()
src, out = os.path.join(d, "src"), os.path.join(d, "out")
os.makedirs(src)
open(os.path.join(src, "conf.py"), "w").write('project = "zoi"\n')
open(os.path.join(src, "index.rst"), "w").write("Zoi\n===\n\nSome *berg* text.\n")
assert build_main(["-q", "-b", "html", src, out]) == 0
html = open(os.path.join(out, "index.html")).read()
assert "<em>berg</em>" in html
PY
	]=],
		{ VER = version }
	)
	return true
end

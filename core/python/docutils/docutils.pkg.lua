local version = ZOI.VERSION or "0.23.2"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "3b4cb33b027d96ac343360fd4a84c0142d097fd1ad476069df92bfd2ef886bb41734154bf44e7b2945997d729ec4d2899ddbc329ac7348c0940b8b564d530d45"
-- PyPI sdists are not PGP-signed. The hash matches Gentoo's Manifest, and
-- the file matches the sha256 published by PyPI.

metadata({
	name = "docutils",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Docutils -- Python Documentation Utilities",
	website = "https://docutils.sourceforge.io/",
	license = "LicenseRef-Public-Domain AND BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The docutils developers",
		website = "https://docutils.sourceforge.io/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "docutils" },
		hints = { dnf = "python3-docutils", pacman = "python-docutils" },
	},
	tags = { "python", "library", "documentation" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/d/docutils/docutils-" .. version .. ".tar.gz",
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
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
		},
	},
})

local src = "docutils-" .. version

function build()
	python.build(src, { skip_dependency_check = true })
end

function package()
	python.install(src)
	zlicense(src .. "/COPYING.rst")
	zlicense(src .. "/licenses/BSD-2-Clause.rst")
end

function test()
	-- The packaged version, and reStructuredText rendered to HTML.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('docutils') == sys.argv[1], version('docutils')
from docutils.core import publish_string
html = publish_string("Title\n=====\n\nSome *zoi* text.\n", writer_name="html5")
assert b"<em>zoi</em>" in html
assert b"<h1" in html
PY
	]=],
		{ VER = version }
	)
	return true
end

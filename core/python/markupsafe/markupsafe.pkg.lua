local version = ZOI.VERSION or "3.0.4"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "032a791bdc82ddb8cb7a24ee767ae87bd996af2a7195c9272bff7affc0bb63ffe664f54c785335d917b2fa23f45c74fd3b41e51ed46c0eef7a44f005070311f1"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256 and Gentoo's Manifest.

metadata({
	name = "markupsafe",
	repo = "core/python",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Safely add untrusted strings to HTML/XML markup",
	website = "https://palletsprojects.com/p/markupsafe/",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The markupsafe developers",
		website = "https://palletsprojects.com/p/markupsafe/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "html", "template" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/m/markupsafe/markupsafe-" .. version .. ".tar.gz",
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
					"zoi:@core/gcc",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/glibc",
		},
	},
})

local src = "markupsafe-" .. version

function build()
	python.build(src, { skip_dependency_check = true })
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE.txt")
end

function test()
	-- The packaged version, its compiled speedups, and text escaped while
	-- Markup is kept.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('markupsafe') == sys.argv[1], version('markupsafe')
from markupsafe import Markup, escape
import markupsafe._speedups
assert escape("<a href='x'>") == "&lt;a href=&#39;x&#39;&gt;"
assert escape(Markup("<b>")) == "<b>"
assert Markup("<p>{}</p>").format("<i>") == "<p>&lt;i&gt;</p>"
PY
	]=],
		{ VER = version }
	)
	return true
end

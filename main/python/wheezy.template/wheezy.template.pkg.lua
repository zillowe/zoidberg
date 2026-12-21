local version = ZOI.VERSION or "3.2.8"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- PyPI sdists are not PGP-signed. The hash is the sha256 PyPI publishes for
-- the sdist (its JSON API).
local sha256 = "4317471c0cb41a400874e05cd1cc5cf20c202408a5526a9a1adc333603c2cacc"

-- As Arch Linux's python-wheezy-template: a lightweight template engine
-- (hotdoc's HTML output), a wheel built with setuptools and, as Arch, its
-- modules compiled with Cython. Upstream's tests need pytest; test()
-- renders a template with the compiled modules.

metadata({
	name = "wheezy.template",
	repo = "main/python",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A lightweight template library",
	website = "https://github.com/akornatskyy/wheezy.template",
	git = "https://github.com/akornatskyy/wheezy.template",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Andriy Kornatskyy",
		website = "https://github.com/akornatskyy",
	},
	bins = { "wheezy.template" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "wheezy.template" },
		hints = {
			dnf = "python3-wheezy-template",
			pacman = "python-wheezy-template",
		},
	},
	tags = { "python", "library", "template", "html" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/w/wheezy.template/wheezy_template-"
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
					"zoi:@core/gcc",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/cython",
					"zoi:@core/python/installer",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/python",
		},
	},
})

local src = "wheezy_template-" .. version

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
assert version('wheezy.template') == sys.argv[1], version('wheezy.template')
import wheezy.template.engine as engine_mod
assert engine_mod.__file__.endswith(".so"), engine_mod.__file__
from wheezy.template.engine import Engine
from wheezy.template.ext.core import CoreExtension
from wheezy.template.loader import DictLoader
engine = Engine(loader=DictLoader({"t": "@require(name)\nHello, @name!"}), extensions=[CoreExtension()])
assert engine.get_template("t").render({"name": "zoi"}).strip() == "Hello, zoi!"
PY
	]=],
		{ VER = version }
	)
	return true
end

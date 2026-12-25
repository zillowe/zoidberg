local version = ZOI.VERSION or "4.69.1"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- Upstream's sdist from PyPI; the hash is PyPI's published sha256.
local sha256 = "d09a2ea8ed4c71ac52e789ba9313da3e26cee3f812400d7e8a8b3a38d0f98dfe"

-- fontTools, for reading, changing and writing fonts, as Arch Linux's
-- python-fonttools: with the Cython modules. Matplotlib embeds fonts with
-- it.

metadata({
	name = "fonttools",
	repo = "main/python",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library and tools to manipulate fonts",
	website = "https://fonttools.readthedocs.io/",
	git = "https://github.com/fonttools/fonttools",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Just van Rossum, Behdad Esfahbod and the fontTools authors",
		website = "https://fonttools.readthedocs.io/",
	},
	bins = { "fonttools", "pyftmerge", "pyftsubset", "ttx" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	compat = {
		hints = { dnf = "fonttools", pacman = "python-fonttools", apt = "python3-fonttools" },
	},
	tags = { "python", "library", "cli", "fonts" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/f/fonttools/fonttools-" .. version .. ".tar.gz",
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
					"zoi:@core/gzip",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/cython",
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
			"zoi:@core/glibc",
			"zoi:@core/python",
		},
	},
})

local src = "fonttools-" .. version

function build()
	sh.run([[
		cd "$SRC"
		export FONTTOOLS_WITH_CYTHON=1
		python -m build --wheel --no-isolation
	]], { SRC = src })
end

function package()
	python.install(src)

	zlicense(src .. "/LICENSE")
end

function test()
	-- The staged modules, compiled ones included.
	sh.run(
		[[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - <<'PY'
from fontTools.misc import bezierTools
from fontTools.ttLib import TTFont
assert bezierTools.COMPILED
assert bezierTools.calcQuadraticBounds((0, 0), (50, 100), (100, 0)) == (0, 0, 100, 50)
PY
		test -x "$ROOT/usr/bin/ttx"
	]],
		{ SRC = src }
	)
	return true
end

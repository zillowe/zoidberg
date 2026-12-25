local version = ZOI.VERSION or "26.2.1"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- Upstream's sdist from PyPI; the hash is PyPI's published sha256.
local sha256 = "679132bfdc225c5ee40c024fc42519954767c387f950dc6751946c586bccdc6d"

-- cattrs, which turns attrs classes into plain data and back, as Arch
-- Linux's python-cattrs. Blender (@main/blender) uses it.

metadata({
	name = "cattrs",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "Composable complex class support for attrs",
	website = "https://catt.rs/",
	git = "https://github.com/python-attrs/cattrs",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Tin Tvrtkovic and the cattrs contributors",
		website = "https://catt.rs/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	compat = {
		hints = { dnf = "python3-cattrs", pacman = "python-cattrs", apt = "python3-cattrs" },
	},
	tags = { "python", "library" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/c/cattrs/cattrs-" .. version .. ".tar.gz",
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
					"zoi:@core/python/attrs",
					"zoi:@core/python/build",
					"zoi:@core/python/hatch-vcs",
					"zoi:@core/python/hatchling",
					"zoi:@core/python/installer",
					"zoi:@core/python/typing-extensions",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/python/attrs",
			"zoi:@core/python/typing-extensions",
		},
	},
})

local src = "cattrs-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)

	zlicense(src .. "/LICENSE")
end

function test()
	-- The staged module turns data into an object and back.
	sh.run(
		[[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - <<'PY'
import attrs, cattrs
@attrs.define
class Point:
    x: int
    y: list[int]
point = cattrs.structure({"x": "1", "y": ["2", 3]}, Point)
assert point == Point(1, [2, 3])
assert cattrs.unstructure(point) == {"x": 1, "y": [2, 3]}
PY
	]],
		{ SRC = src }
	)
	return true
end

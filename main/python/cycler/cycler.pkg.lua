local version = ZOI.VERSION or "0.12.1"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- Upstream's sdist from PyPI; the hash is PyPI's published sha256.
local sha256 = "88bb128f02ba341da8ef447245a9e138fae777f6a23943da4540077d3601eb1c"

-- cycler, composable style cycles, as Arch Linux's python-cycler.
-- Matplotlib uses it.

metadata({
	name = "cycler",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "Composable style cycles",
	website = "https://matplotlib.org/cycler/",
	git = "https://github.com/matplotlib/cycler",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Matplotlib development team",
		website = "https://matplotlib.org/cycler/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	compat = {
		hints = { dnf = "python3-cycler", pacman = "python-cycler", apt = "python3-cycler" },
	},
	tags = { "python", "library" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/c/cycler/cycler-" .. version .. ".tar.gz",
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
	},
})

local src = "cycler-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)

	zlicense(src .. "/LICENSE")
end

function test()
	-- The sdist has no tests: two cycles added and multiplied.
	sh.run(
		[[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 -c '
from cycler import cycler
color, width = cycler(color="rgb"), cycler(lw=[1, 2, 3])
assert list(color + width)[2] == {"color": "b", "lw": 3}
assert len(color * width) == 9
'
	]]
	)
	return true
end

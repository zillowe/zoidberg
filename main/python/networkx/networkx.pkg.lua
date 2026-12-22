local version = ZOI.VERSION or "3.7"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- PyPI sdists are not PGP-signed. The hash is the sha256 PyPI publishes for
-- the sdist (its JSON API).
local sha256 = "fd77a511bd90f39f3d016351345b52cf5319b813bdca01de3f755d3cca62e96a"

-- As Arch Linux's python-networkx: graphs and graph algorithms in Python,
-- a wheel built with setuptools. Arch also pulls NumPy, SciPy, matplotlib
-- and pandas for the optional algorithms and drawing; of those only NumPy
-- is packaged (@main/python/numpy), so they stay optional here. hotdoc
-- orders its pages with it. Upstream's suite is large and needs
-- scipy; test() runs a few core algorithms.

metadata({
	name = "networkx",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "Python package for creating and manipulating graphs and networks",
	website = "https://networkx.org/",
	git = "https://github.com/networkx/networkx",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Aric Hagberg and the NetworkX developers",
		website = "https://networkx.org/",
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
			dnf = "python3-networkx",
			pacman = "python-networkx",
			apt = "python3-networkx",
		},
	},
	tags = { "python", "library", "graph", "science" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/n/networkx/networkx-"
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
					"zoi:@core/python/installer",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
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

local src = "networkx-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE.txt")
end

function test()
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('networkx') == sys.argv[1], version('networkx')
import networkx as nx
g = nx.DiGraph([("a", "b"), ("b", "c"), ("a", "c")])
assert list(nx.topological_sort(g)) == ["a", "b", "c"]
assert nx.shortest_path(g, "a", "c") == ["a", "c"]
assert nx.is_directed_acyclic_graph(g)
PY
	]=],
		{ VER = version }
	)
	return true
end

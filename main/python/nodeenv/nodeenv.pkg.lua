local version = ZOI.VERSION or "1.12.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- PyPI sdists are not PGP-signed. The hash is the sha256 PyPI publishes for
-- the sdist (its JSON API).
local sha256 = "4ea7f88339310afebc3253f2c7a91b94bacf97d73a36a5c108962abdfaca501e"

-- As Arch Linux's python-nodeenv: isolated Node.js environments. Used here
-- with --node=system (no download), as sphinx-theme-builder does to build
-- Sphinx themes' assets. Upstream's tests download Node.js; test() makes a
-- system-Node.js environment when Node.js is installed.

metadata({
	name = "nodeenv",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "Node.js virtual environment builder",
	website = "https://github.com/ekalinin/nodeenv",
	git = "https://github.com/ekalinin/nodeenv",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Eugene Kalinin",
		website = "https://github.com/ekalinin",
	},
	bins = { "nodeenv" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "nodeenv" },
		hints = {
			dnf = "python3-nodeenv",
			pacman = "python-nodeenv",
			apt = "nodeenv",
		},
	},
	tags = { "python", "nodejs", "cli", "development" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/n/nodeenv/nodeenv-"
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
					"zoi:@core/python/setuptools-scm",
					"zoi:@core/python/wheel",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/make",
			"zoi:@core/python",
			"zoi:@core/python/setuptools",
		},
	},
})

local src = "nodeenv-" .. version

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
assert version('nodeenv') == sys.argv[1], version('nodeenv')
import nodeenv
PY
		PYTHONPATH="$site" python3 "$ROOT/usr/bin/nodeenv" --version | grep -qx "$VER"
	]=],
		{ VER = version }
	)
	return true
end

local version = ZOI.VERSION or "4.1.5"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- PyPI sdists are not PGP-signed. The hash is the sha256 PyPI publishes for
-- the sdist (its JSON API).
local sha256 = "ecf116ecab8a6e45683751760e7b0808a830695ee0323ccb297bb25cb2f40646"

-- As Arch Linux's python-soupsieve: CSS selectors for Beautiful Soup, a
-- wheel built with hatchling. Its tests need Beautiful Soup, which needs
-- this package, and so does importing it (a cycle): test() checks the
-- version and that the files compile. Beautiful Soup's test() selects with
-- it.

metadata({
	name = "soupsieve",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "A modern CSS selector implementation for Beautiful Soup",
	website = "https://facelessuser.github.io/soupsieve/",
	git = "https://github.com/facelessuser/soupsieve",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Isaac Muse",
		website = "https://github.com/facelessuser",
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
			dnf = "python3-soupsieve",
			pacman = "python-soupsieve",
			apt = "python3-soupsieve",
		},
	},
	tags = { "python", "library", "html", "css" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/s/soupsieve/soupsieve-"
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
					"zoi:@core/python/hatchling",
					"zoi:@core/python/installer",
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

local src = "soupsieve-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE.md")
end

function test()
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('soupsieve') == sys.argv[1], version('soupsieve')
from importlib.util import find_spec
from pathlib import Path
files = list(Path(find_spec('soupsieve').origin).parent.glob('*.py'))
assert len(files) > 5, files
for f in files:
    compile(f.read_text(encoding='utf-8'), str(f), 'exec')
PY
	]=],
		{ VER = version }
	)
	return true
end

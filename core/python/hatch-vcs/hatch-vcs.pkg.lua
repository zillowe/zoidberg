local version = ZOI.VERSION or "0.5.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "75731f61b325ab757a681dfc4b28d78f998961b4f96ae0070209a7a1ac96a28e27beecedef41aed08e9538f4136dcac29a3cc5aa254af2d2ded921d7afb28951"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256.

metadata({
	name = "hatch-vcs",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Hatch plugin for versioning with your preferred VCS",
	website = "https://github.com/ofek/hatch-vcs",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The hatch-vcs developers",
		website = "https://github.com/ofek/hatch-vcs",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "build-tool", "version" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/h/hatch-vcs/hatch_vcs-" .. version .. ".tar.gz",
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
					"zoi:@core/python/hatchling",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/python/hatchling",
			"zoi:@core/python/setuptools-scm",
		},
	},
	-- What the package imports: Zoi installs the test group for test(), not
	-- the runtime one.
	test = {
		required = {
			"zoi:@core/python/setuptools-scm",
		},
	},
})

local src = "hatch_vcs-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE.txt")
end

function test()
	-- The packaged version, and its hatch plugin (version source "vcs")
	-- registered for hatchling to find.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('hatch-vcs') == sys.argv[1], version('hatch-vcs')
from importlib.metadata import entry_points
assert any(ep.dist.name == "hatch-vcs" or ep.dist.name == "hatch_vcs" for ep in entry_points(group="hatch"))
from hatch_vcs.version_source import VCSVersionSource
assert VCSVersionSource.PLUGIN_NAME == "vcs"
PY
	]=],
		{ VER = version }
	)
	return true
end

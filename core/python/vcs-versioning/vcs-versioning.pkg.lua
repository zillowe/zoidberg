local version = ZOI.VERSION or "2.6.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "dcae42cc2daa2918096c100d17dd2a9de7f83e79db98194bbc7ed4508dc9f90ab2ac26d8164f8ae0cd0b69ef0879e12d243b479ebe15338ad4ea872d4182a0d2"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256 and Gentoo's Manifest.

metadata({
	name = "vcs-versioning",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "The blessed package to manage your versions by vcs metadata",
	website = "https://github.com/pypa/setuptools-scm",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The vcs-versioning developers",
		website = "https://github.com/pypa/setuptools-scm",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "vcs-versioning" },
		hints = { dnf = "python3-vcs-versioning", pacman = "python-vcs-versioning" },
	},
	tags = { "python", "library", "build-tool", "version" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/v/vcs-versioning/vcs_versioning-" .. version .. ".tar.gz",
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
					"zoi:@core/python/packaging",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/typing-extensions",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/python/packaging",
			"zoi:@core/python/setuptools",
		},
	},
})

local src = "vcs_versioning-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE.txt")
end

function test()
	-- The packaged version and the module importing.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('vcs-versioning') == sys.argv[1], version('vcs-versioning')
import vcs_versioning
PY
	]=],
		{ VER = version }
	)
	return true
end

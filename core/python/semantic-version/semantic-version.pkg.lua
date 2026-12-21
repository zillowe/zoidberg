local version = ZOI.VERSION or "2.10.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "869a3901d4fc12acb285c94175011ed03dc00b35ab687c67dda458cffab5666cea21bc1b4bf75ef4edeb83b8080452a1c1470248eee54bbd269614a8cab132dc"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256 and Gentoo's Manifest.

metadata({
	name = "semantic-version",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "A library implementing the 'SemVer' scheme",
	website = "https://github.com/rbarrois/python-semanticversion",
	license = "BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The semantic-version developers",
		website = "https://github.com/rbarrois/python-semanticversion",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "version" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/s/semantic-version/semantic_version-" .. version .. ".tar.gz",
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

local src = "semantic_version-" .. version

function build()
	python.build(src, { skip_dependency_check = true })
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- The packaged version, and SemVer versions compared and matched against
	-- a specification.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('semantic-version') == sys.argv[1], version('semantic-version')
from semantic_version import SimpleSpec, Version
assert Version("1.10.0") > Version("1.9.9")
assert Version("1.0.0-rc.1") < Version("1.0.0")
spec = SimpleSpec(">=1.36,<2")
assert spec.match(Version("1.40.0")) and not spec.match(Version("2.0.0"))
PY
	]=],
		{ VER = version }
	)
	return true
end

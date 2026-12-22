local version = ZOI.VERSION or "0.7.1"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- The PyPI sdist (not PGP-signed); the hash matches Fedora's sources file
-- (sha512). Arch Linux builds the unsigned git tag of the same release.
local sha512 =
	"93c1e077b22a278011497f3b3f4409b5259e0077768caa121e0f078f80f39c082f3870eaaf4bad5166fe8c3b2d169ccdea62c2840ba6969240a8371cef34c4d5"

-- XML bomb and external entity protection for the standard library's XML
-- parsers, as Arch Linux's python-defusedxml. wsdd parses the network's
-- WS-Discovery messages with it when it is installed.

metadata({
	name = "defusedxml",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "XML bomb protection for Python stdlib modules",
	website = "https://github.com/tiran/defusedxml",
	git = "https://github.com/tiran/defusedxml",
	license = "PSF-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Christian Heimes",
		website = "https://github.com/tiran",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "xml", "security" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/d/defusedxml/defusedxml-" .. version .. ".tar.gz",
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

local src = "defusedxml-" .. version

function build()
	python.build(src, { skip_dependency_check = true })
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- The packaged version, and an entity expansion bomb refused.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('defusedxml') == sys.argv[1], version('defusedxml')
from defusedxml import EntitiesForbidden
from defusedxml.ElementTree import fromstring
assert fromstring('<a>b</a>').text == 'b'
try:
    fromstring('<!DOCTYPE x [<!ENTITY e "zzz">]><x>&e;</x>')
except EntitiesForbidden:
    pass
else:
    raise SystemExit('entity not refused')
PY
	]=],
		{ VER = version }
	)
	return true
end

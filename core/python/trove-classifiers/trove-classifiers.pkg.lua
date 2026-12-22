local version = ZOI.VERSION or "2026.9.21.13"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "38cc0c21213a765d32ccf833d16d3056a47a1c9802b3f36ebcff392997106d1707d3dbee84b55b04b65d608c8beb7400ec3e586970b01778871be795207325d6"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256 and Gentoo's Manifest.

metadata({
	name = "trove-classifiers",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Canonical source for classifiers on PyPI (pypi.org)",
	website = "https://github.com/pypa/trove-classifiers",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The trove-classifiers developers",
		website = "https://github.com/pypa/trove-classifiers",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "trove-classifiers" },
		hints = { dnf = "python3-trove-classifiers", pacman = "python-trove-classifiers" },
	},
	tags = { "python", "library", "packaging" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/t/trove-classifiers/trove_classifiers-" .. version .. ".tar.gz",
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
					"zoi:@core/python/calver",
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

local src = "trove_classifiers-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- The packaged version, and known classifiers listed, a made-up one not.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('trove-classifiers') == sys.argv[1], version('trove-classifiers')
from trove_classifiers import classifiers
assert "License :: OSI Approved :: MIT License" in classifiers
assert "Programming Language :: Python :: 3" in classifiers
assert "Zoi :: Not A Classifier" not in classifiers
PY
	]=],
		{ VER = version }
	)
	return true
end

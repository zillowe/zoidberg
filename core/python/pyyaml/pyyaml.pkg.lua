local version = ZOI.VERSION or "6.0.5"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "b8e95c16aa8071e7a8da139835b6ea4b16bff9ed2f6134b6b959435699f2e198354c37645da18616c15719b3c96542e3aa367958f02c278e80ef4a8de1c884bc"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256.
-- Built with the LibYAML bindings (yaml._yaml), as Arch Linux.

metadata({
	name = "pyyaml",
	repo = "core/python",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "YAML parser and emitter for Python",
	website = "https://pyyaml.org/",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The pyyaml developers",
		website = "https://pyyaml.org/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "yaml", "parser" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/p/pyyaml/pyyaml-" .. version .. ".tar.gz",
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
					"zoi:@core/python/cython",
					"zoi:@core/libyaml",
					"zoi:@core/gcc",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/libyaml",
			"zoi:@core/glibc",
		},
	},
})

local src = "pyyaml-" .. version

function build()
	python.build(src, { skip_dependency_check = true })
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- The packaged version, and YAML loaded and dumped through the libyaml
	-- bindings (CSafeLoader, CSafeDumper).
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('pyyaml') == sys.argv[1], version('pyyaml')
import yaml
data = yaml.load("zoi:\n  version: 1.36\n  tags: [a, b]\n", Loader=yaml.CSafeLoader)
assert data == {"zoi": {"version": 1.36, "tags": ["a", "b"]}}, data
assert yaml.load(yaml.dump(data, Dumper=yaml.CSafeDumper), Loader=yaml.CSafeLoader) == data
PY
	]=],
		{ VER = version }
	)
	return true
end

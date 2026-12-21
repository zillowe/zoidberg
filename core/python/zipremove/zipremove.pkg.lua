local version = ZOI.VERSION or "0.10.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "d71fef5af1195df6b8b54c0c0f109cb465357b0ff625d438c071f2ea54461ecfe6c72d11420dfaf5c3bb3d4b502dec21489a73252fcf2956c7cae60639df5c7f"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256.

metadata({
	name = "zipremove",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Extend `zipfile` with remove-related capabilities",
	website = "https://github.com/tox-dev/zipremove",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The zipremove developers",
		website = "https://github.com/tox-dev/zipremove",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "zip", "archive" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/z/zipremove/zipremove-" .. version .. ".tar.gz",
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

local src = "zipremove-" .. version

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
assert version('zipremove') == sys.argv[1], version('zipremove')
import zipremove
PY
	]=],
		{ VER = version }
	)
	return true
end

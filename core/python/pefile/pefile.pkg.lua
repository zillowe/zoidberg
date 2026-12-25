local version = ZOI.VERSION or "2024.8.26"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "62781f2ab84040a13304ce550dd1e943991df152c5f2951281906e837b1659694051a074ff49cd08d5d508e9b70009b56418a4237511c4464c4eba9bda4bccf7"
-- PyPI sdists are not PGP-signed. The hash matches Gentoo's Manifest, and
-- the file matches the sha256 published by PyPI.

metadata({
	name = "pefile",
	repo = "core/python",
	version = version,
	revision = "3",
	-- Moved from @core/python-pefile.
	replaces = { "@core/python-pefile<=2024.8.26" },
	description = "Python PE parsing module",
	website = "https://github.com/erocarrera/pefile",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Ero Carrera",
		website = "https://github.com/erocarrera/pefile",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "pe", "parser" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/p/pefile/pefile-" .. version .. ".tar.gz",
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
					"zoi:@core/tar",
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

local src = "pefile-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- The packaged version, its machine type table, and data that is not a PE
	-- file rejected.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('pefile') == sys.argv[1], version('pefile')
import pefile
assert pefile.MACHINE_TYPE["IMAGE_FILE_MACHINE_AMD64"] == 0x8664
try:
    pefile.PE(data=b"MZ" + b"\0" * 62)
except pefile.PEFormatError:
    pass
else:
    raise AssertionError("not a PE file, but accepted")
PY
	]=],
		{ VER = version }
	)
	return true
end

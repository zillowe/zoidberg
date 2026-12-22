local version = ZOI.VERSION or "2.1.1"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "60299646ae72e54155a3ca220f00a2b2fee079276a01ff13e30fb6af0d19b07fb4ae539af55e4704ce2081d34c4a3079ef43c0dcb2fe854f835f8441b348f7c5"
-- PyPI sdists are not PGP-signed. The hash matches Gentoo's Manifest, and
-- the file matches the sha256 published by PyPI.

metadata({
	name = "cffi",
	repo = "core/python",
	version = version,
	revision = "2",
	-- Moved from @core/python-cffi.
	replaces = { "@core/python-cffi<=2.1.1" },
	debug = { sub_package = true },
	description = "Foreign Function Interface for Python calling C code",
	website = "https://cffi.readthedocs.org/",
	license = "MIT-0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Armin Rigo, Maciej Fijalkowski",
		website = "https://cffi.readthedocs.org/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "cffi-gen-src" },
		hints = { dnf = "python3-cffi", pacman = "python-cffi" },
	},
	tags = { "python", "library", "ffi" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/c/cffi/cffi-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/libffi",
					"zoi:@core/pkgconf",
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
			"zoi:@core/glibc",
			"zoi:@core/libffi",
			"zoi:@core/python",
			"zoi:@core/python/pycparser",
		},
	},
	-- What the package imports: Zoi installs the test group for test(), not
	-- the runtime one.
	test = {
		required = {
			"zoi:@core/python/pycparser",
		},
	},
})

local src = "cffi-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- The packaged version, and the compiled backend calling into libc
	-- (strlen) and managing a C buffer.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('cffi') == sys.argv[1], version('cffi')
from cffi import FFI
import _cffi_backend
ffi = FFI()
ffi.cdef("size_t strlen(const char *);")
C = ffi.dlopen(None)
assert C.strlen(b"zoidberg") == 8
assert ffi.string(ffi.new("char[]", b"zoi")) == b"zoi"
PY
	]=],
		{ VER = version }
	)
	return true
end

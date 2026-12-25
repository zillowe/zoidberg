local version = ZOI.VERSION or "25.1.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 =
	"71d3b10c07061e18178c27bf6df783891d5012bac375020a830fca95daecc645d1f2b9f2ae0c1a7270e54723ea17d4ec47ea635518250076f6762334cf73e92a"
-- GitHub's archive of the 25.1.0 tag; the hash matches Alpine Linux's
-- APKBUILD (sha512). Upstream signs nothing. (Arch Linux is at 26.1.0,
-- published with a BLAKE2 sum only.)

-- As Arch Linux's python-argon2-cffi-bindings: a CFFI extension built
-- against the system's libargon2 (ARGON2_CFFI_USE_SYSTEM, as Arch and
-- Alpine Linux build it; the archive has no bundled copy) with setuptools
-- (setuptools-scm told the version) and installed with installer, and
-- upstream's tests.

metadata({
	name = "argon2-cffi-bindings",
	repo = "core/python",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Low-level CFFI bindings for Argon2",
	website = "https://github.com/hynek/argon2-cffi-bindings",
	git = "https://github.com/hynek/argon2-cffi-bindings",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Hynek Schlawack",
		website = "https://hynek.me/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-argon2-cffi-bindings", pacman = "python-argon2-cffi-bindings", apt = "python3-argon2-cffi-bindings" },
	},
	tags = { "python", "library", "crypto", "password" },
	sources = {
		{
			url = "https://github.com/hynek/argon2-cffi-bindings/archive/refs/tags/" .. version .. ".tar.gz",
			name = "argon2-cffi-bindings-" .. version .. ".tar.gz",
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
					"zoi:@core/gzip",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/cffi",
					"zoi:@core/python/installer",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/setuptools-scm",
					"zoi:@core/python/wheel",
					"zoi:@core/tar",
					"zoi:@main/argon2",
					"zoi:@main/argon2:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/python",
			"zoi:@core/python/cffi",
			"zoi:@main/argon2",
		},
	},
	test = {
		required = {
			"zoi:@core/python/pytest",
		},
	},
})

local src = "argon2-cffi-bindings-" .. version

function build()
	sh.run(
		[[
		export ARGON2_CFFI_USE_SYSTEM=1 SETUPTOOLS_SCM_PRETEND_VERSION="$VER"
		cd "$SRC" && python -m build --wheel --no-isolation
	]],
		{ SRC = src, VER = version }
	)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

local check = [==[
from importlib.metadata import version
from _argon2_cffi_bindings import ffi, lib
out = ffi.new('uint8_t[]', 32)
rc = lib.argon2_hash(1, 64, 1, b'password', 8, b'somesalt', 8, out, 32,
    ffi.NULL, 0, lib.Argon2_id, lib.ARGON2_VERSION_13)
assert rc == lib.ARGON2_OK and any(out), rc
assert version('argon2-cffi-bindings') == VER, version('argon2-cffi-bindings')]==]

function test()
	-- Upstream's tests against the staged extension; then it hashes with the
	-- system's libargon2.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		export PYTHONPATH="$site${PYTHONPATH:+:$PYTHONPATH}"
		cd "$SRC"
		PYTHONDONTWRITEBYTECODE=1 python3 -P -m pytest -p no:cacheprovider --import-mode=importlib tests
		python3 -P -c "VER = '$VER'
$CHECK"
	]=],
		{ SRC = src, VER = version, CHECK = check }
	)
	return true
end

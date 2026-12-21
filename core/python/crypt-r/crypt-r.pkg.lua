local version = ZOI.VERSION or "3.13.1"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha256 =
	"5bd46ad51f5b7fe5f0ecf49d8ba2cafd6fbd43aa3bb5efbcaa6b44df6340c1a6"
-- PyPI sdists are not PGP-signed. The sha256 is the one PyPI publishes for
-- the sdist.

-- crypt_r, a copy of the crypt module removed in Python 3.13 (libuser's
-- tests use it), built as Fedora's python-crypt-r (Arch Linux does not
-- package it): the C extension, linked with libxcrypt, built with
-- setuptools and installed with installer.

metadata({
	name = "crypt-r",
	repo = "core/python",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A copy of the crypt module that was removed in Python 3.13",
	website = "https://github.com/fedora-python/crypt_r",
	git = "https://github.com/fedora-python/crypt_r",
	license = "PSF-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Fedora Python SIG",
		website = "https://github.com/fedora-python",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-crypt-r" },
	},
	tags = { "python", "library", "crypto", "password" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/c/crypt_r/crypt_r-" .. version .. ".tar.gz",
			sha256 = sha256,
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
					"zoi:@core/libxcrypt",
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
			"zoi:@core/libxcrypt",
			"zoi:@core/python",
		},
	},
})

local src = "crypt_r-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

local check = [==[
from importlib.metadata import version
import crypt_r
h = crypt_r.crypt('secret', crypt_r.mksalt(crypt_r.METHOD_SHA512))
assert h.startswith('$6$') and crypt_r.crypt('secret', h) == h and crypt_r.crypt('other', h) != h
assert version('crypt_r') == VER, version('crypt_r')]==]

function test()
	-- The staged extension hashes and checks a SHA-512 crypt password.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		export PYTHONPATH="$site${PYTHONPATH:+:$PYTHONPATH}"
		python3 -c "VER = '$VER'
$CHECK"
	]=],
		{ SRC = src, VER = version, CHECK = check }
	)
	return true
end

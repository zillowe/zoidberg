local version = ZOI.VERSION or "1.10.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha256 =
	"d54418207fc47ff3f32e74cc06935709514bf059e4a03f1827d894f0c1e16af4"
-- PyPI sdists are not PGP-signed. The sha256 is the one PyPI publishes
-- for the sdist (Arch Linux builds the tag; Alpine Linux is still at the
-- original project's 1.7.4).

-- As Arch Linux's python-passlib (the maintained continuation of
-- passlib, which now publishes it on PyPI): a wheel built from the sdist
-- and installed with installer, with Arch's optional backends (argon2-cffi
-- for Argon2, bcrypt and scrypt to accelerate those hashes); the built-in
-- hashes need none. test() hashes and verifies passwords with the staged
-- package, through each backend.

metadata({
	name = "passlib",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Comprehensive password hashing framework supporting over 30 schemes",
	website = "https://github.com/notypecheck/passlib",
	git = "https://github.com/notypecheck/passlib",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Eli Collins and the passlib contributors",
		website = "https://github.com/notypecheck/passlib",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-passlib", pacman = "python-passlib", apt = "python3-passlib" },
	},
	tags = { "python", "library", "crypto", "password" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/p/passlib/passlib-" .. version .. ".tar.gz",
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gzip",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/hatchling",
					"zoi:@core/python/installer",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
		},
		optional = {
			"zoi:@core/python/argon2-cffi: Argon2 hashes",
			"zoi:@core/python/bcrypt: faster bcrypt hashes",
			"zoi:@core/python/cryptography: AES-encrypted TOTP wallet keys",
			"zoi:@core/python/scrypt: faster scrypt hashes",
		},
	},
	test = {
		required = {
			"zoi:@core/python/argon2-cffi",
			"zoi:@core/python/bcrypt",
			"zoi:@core/python/scrypt",
		},
	},
})

local src = "passlib-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

local check = [==[
from passlib.hash import md5_crypt, pbkdf2_sha256, sha512_crypt
for h in (sha512_crypt, md5_crypt, pbkdf2_sha256):
    s = h.hash('hunter2')
    assert h.verify('hunter2', s) and not h.verify('hunter3', s)
assert md5_crypt.verify('password', '$1$saltsalt$qjXMvbEw8oaL.CzflDtaK/')
from passlib.hash import argon2, bcrypt, scrypt
argon2.set_backend('argon2_cffi')
bcrypt.set_backend('bcrypt')
scrypt.set_backend('scrypt')
for h in (argon2.using(rounds=1, memory_cost=256), bcrypt.using(rounds=4), scrypt.using(rounds=4)):
    s = h.hash('hunter2')
    assert h.verify('hunter2', s) and not h.verify('hunter3', s), h.name]==]

function test()
	-- SHA-512 crypt, MD5 crypt and PBKDF2 hashes verify, and a wrong
	-- password does not; so do Argon2, bcrypt and scrypt through the
	-- optional backends.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 -c "$CHECK"
	]=],
		{ SRC = src, VER = version, CHECK = check }
	)
	return true
end

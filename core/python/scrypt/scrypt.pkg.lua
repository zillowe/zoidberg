local version = ZOI.VERSION or "0.9.4"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 =
	"8a8a0bbbf23538538d7efaf40e7fd36bf0a05d15ed9dfe9245f2d79751e30562e680c63f3157c8473881225c73554e385f34523be5bcc089e7949d483f01e8ef"
-- GitHub's archive of the v0.9.4 tag; the hash matches Arch Linux's
-- PKGBUILD (sha512). Upstream signs nothing.

-- As Arch Linux's python-scrypt (passlib's scrypt backend): the C extension
-- (Colin Percival's scrypt, with OpenSSL) built with setuptools and
-- installed with installer, and upstream's tests.

metadata({
	name = "scrypt",
	repo = "core/python",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Bindings for the scrypt key derivation function library",
	website = "https://github.com/holgern/py-scrypt",
	git = "https://github.com/holgern/py-scrypt",
	license = "BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Magnus Hallin and Holger Nahrstaedt",
		website = "https://github.com/holgern/py-scrypt",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-scrypt", pacman = "python-scrypt", apt = "python3-scrypt" },
	},
	tags = { "python", "library", "crypto", "password" },
	sources = {
		{
			url = "https://github.com/holgern/py-scrypt/archive/v" .. version .. ".tar.gz",
			name = "scrypt-" .. version .. ".tar.gz",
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
					"zoi:@core/openssl",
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
			"zoi:@core/openssl",
			"zoi:@core/python",
		},
	},
	test = {
		required = {
			"zoi:@core/python/pytest",
		},
	},
})

local src = "py-scrypt-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

local check = [==[
from importlib.metadata import version
import scrypt
k = scrypt.hash('password', 'NaCl', N=1024, r=8, p=16)
assert k.hex().startswith('fdbabe1c9d3472007856e7190d01e9fe'), k.hex()
assert scrypt.decrypt(scrypt.encrypt(b'data', 'pw', maxtime=0.05), 'pw') == 'data'
assert version('scrypt') == VER, version('scrypt')]==]

function test()
	-- Upstream's tests against the staged extension (the tree's sources kept
	-- off the path); then RFC 7914's test vector and a round trip.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		export PYTHONPATH="$site${PYTHONPATH:+:$PYTHONPATH}"
		cd "$SRC"
		PYTHONDONTWRITEBYTECODE=1 python3 -P -m pytest -p no:cacheprovider --import-mode=importlib
		python3 -c "VER = '$VER'
$CHECK"
	]=],
		{ SRC = src, VER = version, CHECK = check }
	)
	return true
end

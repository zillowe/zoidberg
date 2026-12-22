local version = ZOI.VERSION or "2.15.1"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha256 =
	"4f259e80cdfb6b3fc18a7de51fd1ef9ec79652f25019bae68975ca2468a34df8"
-- PyPI sdists are not PGP-signed. The sha256 is the one PyPI publishes
-- for the sdist (Alpine Linux and Arch Linux build the tag).

-- As Arch Linux's python-pyjwt (with cryptography for the RSA and EC
-- algorithms): a wheel built from the sdist and installed with installer,
-- and upstream's tests against it as Arch Linux runs them.

metadata({
	name = "pyjwt",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "JSON Web Token implementation in Python",
	website = "https://pyjwt.readthedocs.io/",
	git = "https://github.com/jpadilla/pyjwt",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "José Padilla",
		website = "https://github.com/jpadilla/pyjwt",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-jwt", pacman = "python-pyjwt", apt = "python3-jwt" },
	},
	tags = { "python", "library", "crypto", "web" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/p/pyjwt/pyjwt-" .. version .. ".tar.gz",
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
			"zoi:@core/python/cryptography",
		},
	},
	test = {
		required = {
			"zoi:@core/python/cryptography",
			"zoi:@core/python/pytest",
		},
	},
})

local src = "pyjwt-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

local check = [==[
import jwt
from cryptography.hazmat.primitives.asymmetric import ec
t = jwt.encode({'sub': 'zoi'}, 'secret', algorithm='HS256')
assert jwt.decode(t, 'secret', algorithms=['HS256']) == {'sub': 'zoi'}
k = ec.generate_private_key(ec.SECP256R1())
t = jwt.encode({'sub': 'parlex'}, k, algorithm='ES256')
assert jwt.decode(t, k.public_key(), algorithms=['ES256'])['sub'] == 'parlex']==]

function test()
	-- Upstream's tests against the staged package; then an HS256 and an
	-- ES256 token round trip.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		cd "$SRC"
		PYTHONPATH="$site" python3 -m pytest -p no:cacheprovider
		cd - >/dev/null
		PYTHONPATH="$site" python3 -c "$CHECK"
	]=],
		{ SRC = src, VER = version, CHECK = check }
	)
	return true
end

local version = ZOI.VERSION or "1.6.2"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- The PyPI sdist; the hash is PyPI's published sha256 (its JSON API).
-- PyPI sdists are not PGP-signed. The bundled libsodium is not built:
-- SODIUM_INSTALL=system links @core/libsodium, as Arch Linux does.
local sha256 = "018494d6d696ae03c7e656e5e74cdfd8ea1326962cc401bcf018f1ed8436811c"

-- PyNaCl, Python bindings to libsodium (through cffi), as Arch Linux's
-- python-pynacl. Proton's VPN library (@main/python/proton-vpn-api-core)
-- makes its WireGuard and certificate keys (Ed25519/X25519) with it.

metadata({
	name = "pynacl",
	repo = "main/python",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Python binding to the Networking and Cryptography (NaCl) library",
	website = "https://github.com/pyca/pynacl",
	git = "https://github.com/pyca/pynacl",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The PyNaCl developers",
		website = "https://github.com/pyca/pynacl",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	compat = {
		hints = { dnf = "python3-pynacl", pacman = "python-pynacl", apt = "python3-nacl" },
	},
	tags = { "python", "library", "crypto", "libsodium" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/p/pynacl/pynacl-" .. version .. ".tar.gz",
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
					"zoi:@core/libsodium",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/cffi",
					"zoi:@core/python/installer",
					"zoi:@core/python/pycparser",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/python/hypothesis",
			"zoi:@core/python/pytest",
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/libsodium",
			"zoi:@core/python",
			"zoi:@core/python/cffi",
		},
	},
})

local src = "pynacl-" .. version

function build()
	sh.run([[cd "$SRC" && SODIUM_INSTALL=system python -m build --wheel --no-isolation]], { SRC = src })
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests (as Arch Linux's check()) against the staged
	-- package, which must link the system libsodium; then a signature and
	-- a sealed box.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		readelf -d "$site"/nacl/_sodium*.so | grep -q 'libsodium\.so'
		(cd "$SRC" && PYTHONPATH="$site" python3 -P -m pytest -q -p no:cacheprovider tests)
		PYTHONPATH="$site" python3 -P - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('PyNaCl') == sys.argv[1], version('PyNaCl')
from nacl.signing import SigningKey
from nacl.public import PrivateKey, SealedBox
sk = SigningKey.generate()
assert sk.verify_key.verify(sk.sign(b'zoi')) == b'zoi'
pk = PrivateKey.generate()
assert SealedBox(pk).decrypt(SealedBox(pk.public_key).encrypt(b'zoi')) == b'zoi'
PY
	]=],
		{ SRC = src, VER = version }
	)
	return true
end

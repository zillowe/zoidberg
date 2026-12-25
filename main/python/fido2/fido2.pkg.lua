local version = ZOI.VERSION or "2.3.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- The PyPI sdist; the hash is PyPI's published sha256 (its JSON API).
-- Yubico signs its git tags and GitHub release assets, not the PyPI
-- sdist (Arch Linux builds the signed tag, which needs a checkout).
local sha256 = "59e49df81d8f471966648e694be02f21a7ca2e4eb2fac3a03da6db8c54aa56d8"

-- python-fido2, Yubico's FIDO 2.0/U2F library (CTAP over HID, WebAuthn
-- data classes), as Arch Linux's python-fido2. Proton's VPN library
-- (@main/python/proton-vpn-api-core) signs in with security keys through
-- it. The optional PC/SC transport (pyscard) is not packaged, as it is
-- optional in Arch Linux too.

metadata({
	name = "fido2",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "Library for FIDO 2.0, including communication with a device over USB",
	website = "https://github.com/Yubico/python-fido2",
	git = "https://github.com/Yubico/python-fido2",
	license = "BSD-2-Clause AND Apache-2.0 AND MPL-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Yubico AB",
		website = "https://developers.yubico.com/python-fido2/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	compat = {
		hints = { dnf = "python3-fido2", pacman = "python-fido2", apt = "python3-fido2" },
	},
	tags = { "python", "library", "fido2", "webauthn", "security" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/f/fido2/fido2-" .. version .. ".tar.gz",
			sha256 = sha256,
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
					"zoi:@core/python/poetry-core",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/python/cryptography",
			"zoi:@core/python/pytest",
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/python/cryptography",
		},
	},
})

local src = "fido2-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests (as Arch Linux's check(); without --no-device, the
	-- ones needing a device wait for one for ever; test_pcsc.py needs
	-- pyscard, which is not packaged) against the staged package, then a CBOR
	-- round trip and a COSE key.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		(cd "$SRC" && PYTHONPATH="$site" python3 -P -m pytest -q -p no:cacheprovider --no-device --ignore=tests/test_pcsc.py tests)
		PYTHONPATH="$site" python3 -P - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('fido2') == sys.argv[1], version('fido2')
from fido2 import cbor
from fido2.cose import ES256
from cryptography.hazmat.primitives.asymmetric import ec
data = {1: b'zoi', 'a': [1, 2, True]}
assert cbor.decode(cbor.encode(data)) == data
key = ec.generate_private_key(ec.SECP256R1()).public_key()
assert ES256.from_cryptography_key(key)[3] == -7
PY
	]=],
		{ SRC = src, VER = version }
	)
	return true
end

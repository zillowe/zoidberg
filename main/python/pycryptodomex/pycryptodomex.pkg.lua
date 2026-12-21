local version = ZOI.VERSION or "3.24.2"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- The PyPI sdist; the hash is PyPI's published sha256 (its JSON API).
-- PyPI sdists are not PGP-signed. (Arch Linux, Alpine Linux and Fedora
-- build GitHub's archive of the v3.24.2x tag.)
local sha256 = "e4dbc29e2575365d15e272f769329106277649aea081e2119cf43d66950f8f8f"

-- PyCryptodome as the Cryptodome package (pycryptodomex: it does not
-- replace the old PyCrypto's Crypto package), built as Arch Linux's
-- python-pycryptodomex, with its C extensions. yt-dlp (@main/yt-dlp)
-- decrypts AES-128 HLS streams with it. Arch runs no tests; test() runs
-- upstream's self-test against the staged package.

metadata({
	name = "pycryptodomex",
	repo = "main/python",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Self-contained Python package of low-level cryptographic primitives",
	website = "https://www.pycryptodome.org/",
	git = "https://github.com/Legrandin/pycryptodome",
	license = "BSD-2-Clause AND Unlicense",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Helder Eijs and the PyCryptodome contributors",
		website = "https://github.com/Legrandin/pycryptodome",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	compat = {
		hints = { dnf = "python3-pycryptodomex", pacman = "python-pycryptodomex", apt = "python3-pycryptodome" },
	},
	tags = { "python", "library", "cryptography" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/p/pycryptodomex/pycryptodomex-"
				.. version
				.. ".tar.gz",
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
			"zoi:@core/glibc",
			"zoi:@core/python",
		},
	},
})

local src = "pycryptodomex-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zdoc(src .. "/README.rst")
	zlicense(src .. "/LICENSE.rst")
end

function test()
	-- Upstream's self-test against the staged package (the test vectors
	-- packaged separately upstream are skipped), then an AES-GCM round trip
	-- through the C extension.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		ls "$site"/Cryptodome/Cipher/_raw_aes*.so >/dev/null
		cd "$(mktemp -d "$PWD/pycryptodomex-test.XXXXXX")"
		PYTHONPATH="$site" python3 -P -m Cryptodome.SelfTest --skip-slow-tests
		PYTHONPATH="$site" python3 -P - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('pycryptodomex') == sys.argv[1], version('pycryptodomex')
from Cryptodome.Cipher import AES
from Cryptodome.Random import get_random_bytes
key = get_random_bytes(16)
c = AES.new(key, AES.MODE_GCM)
ct, tag = c.encrypt_and_digest(b'zoidberg')
d = AES.new(key, AES.MODE_GCM, nonce=c.nonce)
assert d.decrypt_and_verify(ct, tag) == b'zoidberg'
PY
	]=],
		{ VER = version }
	)
	return true
end

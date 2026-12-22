local version = ZOI.VERSION or "26.5.1"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- The PyPI sdist; the hash is PyPI's published sha256 (its JSON API).
-- PyPI sdists are not PGP-signed.
local sha256 = "390635a570ced549027a8cad18315b2a08c6c6fa06a71d6ad0cd3bb40bb1fcaa"

-- pyOpenSSL, the OpenSSL wrapper built on cryptography, as Arch Linux's
-- python-pyopenssl. Proton's core library (@main/python/proton-core) pins
-- its API's TLS certificates with it. This release takes cryptography 49
-- to 51 (@core/python/cryptography).

metadata({
	name = "pyopenssl",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "Python wrapper module around the OpenSSL library",
	website = "https://pyopenssl.org/",
	git = "https://github.com/pyca/pyopenssl",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The pyOpenSSL developers",
		website = "https://github.com/pyca/pyopenssl",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	compat = {
		hints = { dnf = "python3-pyOpenSSL", pacman = "python-pyopenssl", apt = "python3-openssl" },
	},
	tags = { "python", "library", "openssl", "tls", "crypto" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/p/pyopenssl/pyopenssl-" .. version .. ".tar.gz",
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
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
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
	-- What the package imports: Zoi installs the test group for test(), not
	-- the runtime one.
	test = {
		required = {
			"zoi:@core/python/cryptography",
		},
	},
})

local src = "pyopenssl-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests need pretend and pytest-rerunfailures, which are
	-- not packaged; the staged module makes a self-signed certificate,
	-- reads it back and creates a TLS client context instead.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('pyOpenSSL') == sys.argv[1], version('pyOpenSSL')
from OpenSSL import crypto, SSL
key = crypto.PKey()
key.generate_key(crypto.TYPE_RSA, 2048)
cert = crypto.X509()
cert.get_subject().CN = 'zoi'
cert.set_serial_number(1)
cert.gmtime_adj_notBefore(0)
cert.gmtime_adj_notAfter(3600)
cert.set_issuer(cert.get_subject())
cert.set_pubkey(key)
cert.sign(key, 'sha256')
pem = crypto.dump_certificate(crypto.FILETYPE_PEM, cert)
assert crypto.load_certificate(crypto.FILETYPE_PEM, pem).get_subject().CN == 'zoi'
SSL.Context(SSL.TLS_CLIENT_METHOD)
PY
	]=],
		{ VER = version }
	)
	return true
end

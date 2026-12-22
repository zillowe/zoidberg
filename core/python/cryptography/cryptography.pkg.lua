local version = ZOI.VERSION or "51.0.1"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "170ddcd3e31995203f71f6cc21adf8dbe251e9dd89d70ea823e90951af689181afbb980a0b4fa43b91c9bf29a7c79c5c87beed0fa691f893b104ca0d9c1d0bfd"
-- PyPI sdists are not PGP-signed (upstream publishes Sigstore provenance
-- only). The hash matches Gentoo's Manifest, and the file matches the
-- sha256 published by PyPI.

metadata({
	name = "cryptography",
	repo = "core/python",
	version = version,
	revision = "1",
	-- Moved from @core/python-cryptography.
	replaces = { "@core/python-cryptography<=50.0.2" },
	debug = { sub_package = true },
	description = "A package designed to expose cryptographic recipes and primitives to Python developers",
	website = "https://github.com/pyca/cryptography",
	license = "Apache-2.0 OR BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Python Cryptographic Authority",
		website = "https://github.com/pyca/cryptography",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "crypto" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/c/cryptography/cryptography-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/llvm:clang",
					"zoi:@core/curl",
					"zoi:@core/llvm:lld",
					"zoi:@core/llvm",
					"zoi:@core/openssl",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/cffi",
					"zoi:@core/python/installer",
					"zoi:@core/maturin:python",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
					"zoi:@core/rust",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glibc",
			"zoi:@core/openssl",
			"zoi:@core/python",
			"zoi:@core/python/cffi",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }
local src = "cryptography-" .. version

function prepare()
	cmd(
		[[
		cd "cryptography-$VER"
		# Fetch the Rust crates pinned (with checksums) in Cargo.lock now, so
		# the build itself runs offline.
		cargo fetch --locked
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "cryptography-$VER"
		# Cross-language LTO as Arch Linux does
		# (https://github.com/pyca/cryptography/issues/9023).
		export CC=clang
		export RUSTFLAGS="${RUSTFLAGS:-} -Clinker-plugin-lto -Clinker=clang -Clink-arg=-fuse-ld=lld"
		export CARGO_NET_OFFLINE=true
		python -m build --wheel --no-isolation
	]],
		opts
	)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
	zlicense(src .. "/LICENSE.APACHE")
	zlicense(src .. "/LICENSE.BSD")
end

function test()
	-- The packaged version, and the Rust and OpenSSL backend at work: Fernet
	-- encryption, an Ed25519 signature, and a self-signed certificate.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('cryptography') == sys.argv[1], version('cryptography')
import datetime
from cryptography import x509
from cryptography.fernet import Fernet
from cryptography.hazmat.primitives import hashes
from cryptography.hazmat.primitives.asymmetric import ed25519
from cryptography.x509.oid import NameOID
f = Fernet(Fernet.generate_key())
assert f.decrypt(f.encrypt(b"zoi")) == b"zoi"
key = ed25519.Ed25519PrivateKey.generate()
key.public_key().verify(key.sign(b"zoi"), b"zoi")
name = x509.Name([x509.NameAttribute(NameOID.COMMON_NAME, "zoi.test")])
now = datetime.datetime.now(datetime.timezone.utc)
cert = (x509.CertificateBuilder().subject_name(name).issuer_name(name)
    .public_key(key.public_key()).serial_number(1)
    .not_valid_before(now).not_valid_after(now + datetime.timedelta(days=1))
    .sign(key, None))
assert cert.subject.get_attributes_for_oid(NameOID.COMMON_NAME)[0].value == "zoi.test"
cert.public_key().verify(cert.signature, cert.tbs_certificate_bytes)
PY
	]=],
		{ VER = version }
	)
	return true
end

local version = ZOI.VERSION or "51.0.1"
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
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	cmd(
		[[
		fetch() {
			for base in \
				"https://files.pythonhosted.org/packages/source/c/cryptography"; do
				curl -sSfL --retry 3 --retry-all-errors "$base/$1" -o "$1" && return 0
			done
			return 1
		}
		fetch "cryptography-$VER.tar.gz"
		echo "$SHA512  cryptography-$VER.tar.gz" | sha512sum -c -
		tar -xf "cryptography-$VER.tar.gz"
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
	cmd(
		[[
		cd "cryptography-$VER"
		python -m installer --destdir="$ROOT" dist/*.whl
	]],
		opts
	)
	zlicense("cryptography-" .. version .. "/LICENSE")
	zlicense("cryptography-" .. version .. "/LICENSE.APACHE")
	zlicense("cryptography-" .. version .. "/LICENSE.BSD")
end

function test()
	cmd(
		[[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 -c "import cryptography.hazmat.bindings._rust"
	]],
		{ check = true }
	)
	return true
end

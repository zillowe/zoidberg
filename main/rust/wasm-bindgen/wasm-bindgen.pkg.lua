local version = ZOI.VERSION or "0.2.130"
-- Upstream publishes no signature (Arch Linux builds GitHub's archive of
-- the tag with a Cargo.lock it keeps beside its PKGBUILD). The source is
-- the crates.io crate of the command line tool (wasm-bindgen-cli, with its
-- Cargo.lock and license files); the hash is crates.io's own published
-- checksum (sha256, the "cksum" of the crates.io index).
local sha256 = "c37f6904387d19a319525c74af274c73912f3871c35555aa49f3ea64ebb2fc7a"

-- The command line half of wasm-bindgen: it reads a WebAssembly module
-- that Rust's #[wasm_bindgen] attributes produced and writes the
-- JavaScript and TypeScript glue for it. @extra/fluxer's build runs it on
-- the web app's WebAssembly crates and needs exactly the version their
-- Cargo.lock locks (it would otherwise `cargo install` one). Built as
-- Arch Linux builds it: the locked dependencies, every feature (TLS
-- through the system OpenSSL as well as rustls) and the three programs.
-- Upstream's tests compile Rust to wasm32, which @core/rust does not
-- ship; test() runs the staged programs instead.

metadata({
	name = "wasm-bindgen",
	repo = "main/rust",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Interoperating JS and Rust code",
	website = "https://wasm-bindgen.github.io/wasm-bindgen/",
	git = "https://github.com/wasm-bindgen/wasm-bindgen",
	license = "MIT OR Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The wasm-bindgen Developers",
		website = "https://wasm-bindgen.github.io/wasm-bindgen/",
	},
	bins = { "wasm-bindgen", "wasm-bindgen-test-runner", "wasm2es6js" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "wasm-bindgen" },
		hints = { pacman = "wasm-bindgen" },
	},
	tags = { "rust", "cli", "webassembly", "javascript", "code-generation" },
	sources = {
		{
			url = "https://static.crates.io/crates/wasm-bindgen-cli/wasm-bindgen-cli-" .. version .. ".crate",
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/openssl",
					"zoi:@core/pkgconf",
					"zoi:@core/rust",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glibc",
			"zoi:@core/openssl",
		},
		optional = {
			"zoi:@core/nodejs: run the tests wasm-bindgen-test-runner drives",
		},
	},
	test = {
		required = {
			"zoi:@core/grep",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
-- As Arch Linux: native-tls links the system OpenSSL.
local opts = { check = true, env = { VER = version, OPENSSL_NO_VENDOR = "1" } }

function prepare()
	-- Crates are fetched into the build directory, so the offline build
	-- below finds them.
	cmd(
		[[
		tar -xf "wasm-bindgen-cli-$VER.crate"
		export CARGO_HOME="$PWD/cargo-home"
		cd "wasm-bindgen-cli-$VER"
		test -s Cargo.lock
		cargo fetch --locked --target "$(rustc -vV | sed -n 's/host: //p')"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		export CARGO_HOME="$PWD/cargo-home"
		cd "wasm-bindgen-cli-$VER"
		cargo build --release --frozen --all-features
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "wasm-bindgen-cli-$VER"
		for b in wasm-bindgen wasm-bindgen-test-runner wasm2es6js; do
			install -Dm755 "target/release/$b" -t "$ROOT/usr/bin"
		done
	]],
		opts
	)
	local src = "wasm-bindgen-cli-" .. version
	zlicense(src .. "/LICENSE-APACHE")
	zlicense(src .. "/LICENSE-MIT")
end

function test()
	-- The staged programs start and report the packaged version, which is
	-- what @extra/fluxer's build checks before it uses wasm-bindgen.
	cmd(
		[[
		"$ROOT/usr/bin/wasm-bindgen" --version | grep -qxF "wasm-bindgen $VER"
		"$ROOT/usr/bin/wasm-bindgen" --help | grep -q -- '--out-dir'
		"$ROOT/usr/bin/wasm2es6js" --help > /dev/null
		test -x "$ROOT/usr/bin/wasm-bindgen-test-runner"
	]],
		opts
	)
	return true
end

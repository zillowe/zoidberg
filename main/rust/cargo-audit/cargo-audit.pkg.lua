local version = ZOI.VERSION or "0.23.0"
local sha512 = "3499920f0f763e7e5871667f80d5a0bc2d6ee26ce955b38a53ba52ba907d586dd20f4cdc3f79342ad2bfee489dfd51d1c2c18aef42eb5a767435f7c9f503a555"
-- Upstream publishes no signature. The source is the crates.io crate, pinned by hash; its sha256 matches crates.io's checksum.

metadata({
	name = "cargo-audit",
	repo = "main/rust",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Audit Cargo.lock files for crates with security vulnerabilities",
	website = "https://rustsec.org/",
	git = "https://github.com/rustsec/rustsec",
	license = "Apache-2.0 OR MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The RustSec Project and the cargo-audit contributors",
		website = "https://github.com/rustsec/rustsec",
	},
	bins = { "cargo-audit" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "cargo-audit" },
		hints = { pacman = "cargo-audit" },
	},
	tags = { "rust", "cargo", "cli", "security" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/rust",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glibc",
			"zoi:@core/rust",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = {
	check = true,
	env = {
		VER = version,
		SHA512 = sha512,
	},
}

function prepare()
	-- Crates are fetched into the build directory, so the offline build
	-- below finds them.
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://static.crates.io/crates/cargo-audit/cargo-audit-$VER.crate" \
			-o "cargo-audit-$VER.crate"
		echo "$SHA512  cargo-audit-$VER.crate" | sha512sum -c -
		tar -xf "cargo-audit-$VER.crate"
		export CARGO_HOME="$PWD/cargo-home"
		cd "cargo-audit-$VER"
		cargo fetch --locked --target "$(rustc -vV | sed -n 's/host: //p')"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		export CARGO_HOME="$PWD/cargo-home"
		cd "cargo-audit-$VER"
		cargo build --release --locked --offline --features fix
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "cargo-audit-$VER"
		install -Dm755 target/release/cargo-audit "$ROOT/usr/bin/cargo-audit"
	]],
		opts
	)
	local src = "cargo-audit-" .. version
	zlicense(src .. "/LICENSE-MIT")
	zlicense(src .. "/LICENSE-APACHE")
	zdoc(src .. "/README.md")
end

function test()
	-- As Cargo runs it (`cargo audit`), with the staged binary first on PATH.
	cmd([[PATH="$ROOT/usr/bin:$PATH" cargo audit --version]], opts)
	return true
end

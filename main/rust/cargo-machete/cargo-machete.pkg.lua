local version = ZOI.VERSION or "0.10.1"
local sha512 = "19c94ec7d7cdfc7a05a998dd7c7253b178477115db3963a8730e980e6e3d858a7fdeddd5e3cd1fce8120396d3ad74243fc809abce3a79885251016c31376cdbd"
-- Upstream publishes no signature. The source is the crates.io crate, pinned by hash; its sha256 matches crates.io's checksum.

metadata({
	name = "cargo-machete",
	repo = "main/rust",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Remove unused Rust dependencies with this one weird trick",
	website = "https://github.com/bnjbvr/cargo-machete",
	git = "https://github.com/bnjbvr/cargo-machete",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Benjamin Bouvier and the cargo-machete contributors",
		website = "https://github.com/bnjbvr/cargo-machete",
	},
	bins = { "cargo-machete" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "cargo-machete" },
		hints = { pacman = "cargo-machete" },
	},
	tags = { "rust", "cargo", "cli" },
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
			"https://static.crates.io/crates/cargo-machete/cargo-machete-$VER.crate" \
			-o "cargo-machete-$VER.crate"
		echo "$SHA512  cargo-machete-$VER.crate" | sha512sum -c -
		tar -xf "cargo-machete-$VER.crate"
		export CARGO_HOME="$PWD/cargo-home"
		cd "cargo-machete-$VER"
		cargo fetch --locked --target "$(rustc -vV | sed -n 's/host: //p')"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		export CARGO_HOME="$PWD/cargo-home"
		cd "cargo-machete-$VER"
		cargo build --release --locked --offline
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "cargo-machete-$VER"
		install -Dm755 target/release/cargo-machete "$ROOT/usr/bin/cargo-machete"
	]],
		opts
	)
	local src = "cargo-machete-" .. version
	zlicense(src .. "/LICENSE.md")
	zdoc(src .. "/README.md")
end

function test()
	-- As Cargo runs it (`cargo machete`), with the staged binary first on PATH.
	cmd([[PATH="$ROOT/usr/bin:$PATH" cargo machete --version]], opts)
	return true
end

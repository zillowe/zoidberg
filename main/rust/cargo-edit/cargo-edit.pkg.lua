local version = ZOI.VERSION or "0.13.14"
local sha512 = "992ff8f77b8cac454a7ee2504e2f0d35b82156734983d68193e1a373dc23398e740b7982c8cd3b1995b44c2da63399189fd6201434cad46cc96beacb00ba2c48"
-- Upstream publishes no signature. The source is the crates.io crate, pinned by hash; its sha256 matches crates.io's checksum.
-- cargo add and cargo rm are part of Cargo itself now; as Arch Linux, only
-- cargo upgrade and cargo set-version are installed.

metadata({
	name = "cargo-edit",
	repo = "main/rust",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Cargo subcommands to upgrade dependencies and set versions (cargo upgrade, cargo set-version)",
	website = "https://github.com/killercup/cargo-edit",
	git = "https://github.com/killercup/cargo-edit",
	license = "MIT OR Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Pascal Hertleif and the cargo-edit contributors",
		website = "https://github.com/killercup/cargo-edit",
	},
	bins = { "cargo-upgrade", "cargo-set-version" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "cargo-upgrade" },
		hints = { pacman = "cargo-edit" },
	},
	tags = { "rust", "cargo", "cli" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/libssh2",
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
			"zoi:@core/libssh2",
			"zoi:@core/openssl",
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
		-- As Arch Linux: the system libssh2.
		LIBSSH2_SYS_USE_PKG_CONFIG = "1",
	},
}

function prepare()
	-- Crates are fetched into the build directory, so the offline build
	-- below finds them.
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://static.crates.io/crates/cargo-edit/cargo-edit-$VER.crate" \
			-o "cargo-edit-$VER.crate"
		echo "$SHA512  cargo-edit-$VER.crate" | sha512sum -c -
		tar -xf "cargo-edit-$VER.crate"
		export CARGO_HOME="$PWD/cargo-home"
		cd "cargo-edit-$VER"
		cargo fetch --locked --target "$(rustc -vV | sed -n 's/host: //p')"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		export CARGO_HOME="$PWD/cargo-home"
		cd "cargo-edit-$VER"
		cargo build --release --locked --offline
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "cargo-edit-$VER"
		install -Dm755 -t "$ROOT/usr/bin" target/release/cargo-upgrade target/release/cargo-set-version
	]],
		opts
	)
	local src = "cargo-edit-" .. version
	zlicense(src .. "/LICENSE-MIT")
	zlicense(src .. "/LICENSE-APACHE")
	zdoc(src .. "/README.md")
end

function test()
	-- As Cargo runs it (`cargo upgrade`), with the staged binary first on PATH.
	cmd([[PATH="$ROOT/usr/bin:$PATH" cargo upgrade --version]], opts)
	return true
end

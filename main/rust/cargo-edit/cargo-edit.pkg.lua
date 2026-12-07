local version = ZOI.VERSION or "0.13.14"
local sha512 = "992ff8f77b8cac454a7ee2504e2f0d35b82156734983d68193e1a373dc23398e740b7982c8cd3b1995b44c2da63399189fd6201434cad46cc96beacb00ba2c48"
-- Upstream publishes no signature. The source is the crates.io crate, pinned by hash; its sha256 matches crates.io's checksum.
-- cargo add and cargo rm are part of Cargo itself now; as Arch Linux, only
-- cargo upgrade and cargo set-version are installed.

metadata({
	name = "cargo-edit",
	repo = "main/rust",
	version = version,
	revision = "2",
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
	-- Portable: the host provides glibc and the GCC runtime (their compat
	-- tables); libssh2 and OpenSSL are installed privately where they are
	-- missing. In user or project scope it goes into the store.
	scopes = { "system", "user", "project" },
	platforms = { "linux-amd64" },
	types = { "source" },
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

-- Where package() stages files: the system root in system scope; in user or
-- project scope the package's store directory (Zoi puts shims in front of
-- the programs there).
local function stage_root()
	if ZOI.scope == "system" then
		return LOCATION.ROOT
	end
	return LOCATION.PKGSTORE
end

-- Where the programs find libraries Zoi installed privately, relative to
-- them (Zoi before 1.31 does not define ZOI.PRIVATE_RPATH).
local private_rpath = ZOI.PRIVATE_RPATH or "$ORIGIN/../lib/zoi-private"

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = {
	check = true,
	env = {
		DEST = stage_root(),
		VER = version,
		SHA512 = sha512,
		PRIVATE_RPATH = private_rpath,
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
		# Cargo hands the flag to the linker without a shell, so the
		# $ORIGIN in it arrives intact.
		export RUSTFLAGS="${RUSTFLAGS:-} -C link-arg=-Wl,-rpath,$PRIVATE_RPATH"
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
		install -Dm755 -t "$DEST/usr/bin" target/release/cargo-upgrade target/release/cargo-set-version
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

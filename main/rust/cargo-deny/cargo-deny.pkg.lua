local version = ZOI.VERSION or "0.22.3"
local sha512 = "d20e62adb45b84c9630f4ada915974b590d8fd2362cfdf28668e0115074ff23e651bf98e60390eb0a765fcc7fdc7f7939a26c55015ee6293e0eb4c09093b5b1d"
-- Upstream publishes no signature. The source is the crates.io crate, pinned by hash; its sha256 matches crates.io's checksum.

metadata({
	name = "cargo-deny",
	repo = "main/rust",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Cargo plugin for linting your dependencies",
	website = "https://embarkstudios.github.io/cargo-deny/",
	git = "https://github.com/EmbarkStudios/cargo-deny",
	license = "MIT OR Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Embark Studios and the cargo-deny contributors",
		website = "https://github.com/EmbarkStudios/cargo-deny",
	},
	bins = { "cargo-deny" },
	scope = "system",
	-- Portable: the host provides glibc and the like (their compat tables),
	-- and in user or project scope it goes into the package store.
	scopes = { "system", "user", "project" },
	platforms = { "linux-amd64" },
	types = { "source" },
	tags = { "rust", "cargo", "cli", "security" },
	sources = {
		{
			url = "https://static.crates.io/crates/cargo-deny/cargo-deny-" .. version .. ".crate",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/pkgconf",
					"zoi:@core/rust",
					"zoi:@core/zstd",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/git",
			"zoi:@core/glibc",
			"zoi:@core/rust",
			"zoi:@core/zstd",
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

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = {
	check = true,
	env = {
		VER = version,
		-- As Arch Linux: the system zstd, not the copy zstd-sys bundles.
		ZSTD_SYS_USE_PKG_CONFIG = "1",
	},
}

function prepare()
	-- Crates are fetched into the build directory, so the offline build
	-- below finds them.
	cmd(
		[[
		tar -xf "cargo-deny-$VER.crate"
		export CARGO_HOME="$PWD/cargo-home"
		cd "cargo-deny-$VER"
		cargo fetch --locked --target "$(rustc -vV | sed -n 's/host: //p')"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		export CARGO_HOME="$PWD/cargo-home"
		cd "cargo-deny-$VER"
		cargo build --release --locked --offline
	]],
		opts
	)
end

function package()
	-- Known once there is a staging area, so not when the recipe is loaded.
	opts.env.DEST = stage_root()
	cmd(
		[[
		cd "cargo-deny-$VER"
		install -Dm755 target/release/cargo-deny "$DEST/usr/bin/cargo-deny"
	]],
		opts
	)
	local src = "cargo-deny-" .. version
	zlicense(src .. "/LICENSE-MIT")
	zlicense(src .. "/LICENSE-APACHE")
	zdoc(src .. "/README.md")
end

function test()
	-- As Cargo runs it (`cargo deny`), with the staged binary first on PATH:
	-- in a crate of its own, init writes its configuration file.
	cmd(
		[=[
		export CARGO_HOME="$(mktemp -d "$PWD/cargo-home.XXXXXX")"
		w="$(mktemp -d "$PWD/crate-test.XXXXXX")"
		mkdir -p "$w/zoi/src"
		printf '[package]\nname = "zoi"\nversion = "0.1.0"\nedition = "2021"\n' > "$w/zoi/Cargo.toml"
		printf 'fn main() {}\n' > "$w/zoi/src/main.rs"
		cd "$w/zoi"
		export PATH="$ROOT/usr/bin:$PATH"
		cargo deny --version | grep -qF "$VER"
		cargo deny init
		grep -q '^\[licenses\]' deny.toml
		cd - >/dev/null
		rm -rf "$w" "$CARGO_HOME"
	]=],
		opts
	)
	return true
end

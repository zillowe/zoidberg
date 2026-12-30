local version = ZOI.VERSION or "0.9.3"
local sha512 = "60bda75ed1e36aecdab23f43a0fd1936bd6bf504a355de13a454be5c02b99f6769f7ab8426931c490cf0ac66f34cc89603b8430bdbfe8a794bdcff314ae0271a"
-- Upstream publishes no signature. The source is the crates.io crate, pinned by hash; its sha256 matches crates.io's checksum.

metadata({
	name = "cargo-about",
	repo = "main/rust",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Cargo plugin that lists the licenses of a crate and its dependencies",
	website = "https://embarkstudios.github.io/cargo-about/",
	git = "https://github.com/EmbarkStudios/cargo-about",
	license = "MIT OR Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Embark Studios and the cargo-about contributors",
		website = "https://github.com/EmbarkStudios/cargo-about",
	},
	bins = { "cargo-about" },
	scope = "system",
	-- Portable: the host provides glibc and the like (their compat tables),
	-- and in user or project scope it goes into the package store.
	scopes = { "system", "user", "project" },
	platforms = { "linux-amd64" },
	types = { "source" },
	tags = { "rust", "cargo", "cli", "license" },
	sources = {
		{
			url = "https://static.crates.io/crates/cargo-about/cargo-about-" .. version .. ".crate",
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
		-- The system zstd, not the copy zstd-sys bundles.
		ZSTD_SYS_USE_PKG_CONFIG = "1",
		-- Zoi splits the debug information off; upstream's profile drops it.
		CARGO_PROFILE_RELEASE_STRIP = "none",
	},
}

function prepare()
	-- Crates are fetched into the build directory, so the offline build
	-- below finds them.
	cmd(
		[[
		tar -xf "cargo-about-$VER.crate"
		export CARGO_HOME="$PWD/cargo-home"
		cd "cargo-about-$VER"
		cargo fetch --locked --target "$(rustc -vV | sed -n 's/host: //p')"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		export CARGO_HOME="$PWD/cargo-home"
		cd "cargo-about-$VER"
		# Without the feature, Cargo leaves the program out and says nothing.
		cargo build --release --locked --offline --features cli
	]],
		opts
	)
end

function package()
	-- Known once there is a staging area, so not when the recipe is loaded.
	opts.env.DEST = stage_root()
	cmd(
		[[
		cd "cargo-about-$VER"
		install -Dm755 target/release/cargo-about "$DEST/usr/bin/cargo-about"
	]],
		opts
	)
	local src = "cargo-about-" .. version
	zlicense(src .. "/LICENSE-MIT")
	zlicense(src .. "/LICENSE-APACHE")
	zdoc(src .. "/README.md")
end

function test()
	-- As Cargo runs it (`cargo about`), with the staged binary first on PATH:
	-- in a crate of its own, init writes its configuration and template, and
	-- generate (offline) finds the crate's own license text with them.
	cmd(
		[=[
		export CARGO_HOME="$(mktemp -d "$PWD/cargo-home.XXXXXX")"
		w="$(mktemp -d "$PWD/crate-test.XXXXXX")"
		mkdir -p "$w/zoi/src"
		printf '[package]\nname = "zoi"\nversion = "0.1.0"\nedition = "2021"\nlicense = "MIT"\n' > "$w/zoi/Cargo.toml"
		printf 'fn main() {}\n' > "$w/zoi/src/main.rs"
		cp "cargo-about-$VER/LICENSE-MIT" "$w/zoi/LICENSE"
		cd "$w/zoi"
		export PATH="$ROOT/usr/bin:$PATH"
		cargo about --version | grep -qF "$VER"
		cargo about init
		printf 'accepted = ["MIT"]\n' > about.toml
		cargo generate-lockfile --offline
		cargo about generate --offline about.hbs > about.html
		grep -q 'MIT License' about.html
		cargo about generate --offline --format json | grep -q '"zoi"'
		cd - >/dev/null
		rm -rf "$w" "$CARGO_HOME"
	]=],
		opts
	)
	return true
end

local version = ZOI.VERSION or "0.10.1"
local sha512 = "19c94ec7d7cdfc7a05a998dd7c7253b178477115db3963a8730e980e6e3d858a7fdeddd5e3cd1fce8120396d3ad74243fc809abce3a79885251016c31376cdbd"
-- Upstream publishes no signature. The source is the crates.io crate, pinned by hash; its sha256 matches crates.io's checksum.

metadata({
	name = "cargo-machete",
	repo = "main/rust",
	version = version,
	revision = "2",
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
	-- Portable: the host provides glibc and the like (their compat tables),
	-- and in user or project scope it goes into the package store.
	scopes = { "system", "user", "project" },
	platforms = { "linux-amd64" },
	types = { "source" },
	tags = { "rust", "cargo", "cli" },
	sources = {
		{
			url = "https://static.crates.io/crates/cargo-machete/cargo-machete-" .. version .. ".crate",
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
	},
}

function prepare()
	-- Crates are fetched into the build directory, so the offline build
	-- below finds them.
	cmd(
		[[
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
	-- Known once there is a staging area, so not when the recipe is loaded.
	opts.env.DEST = stage_root()
	cmd(
		[[
		cd "cargo-machete-$VER"
		install -Dm755 target/release/cargo-machete "$DEST/usr/bin/cargo-machete"
	]],
		opts
	)
	local src = "cargo-machete-" .. version
	zlicense(src .. "/LICENSE.md")
	zdoc(src .. "/README.md")
end

function test()
	-- As Cargo runs it, with the staged binary first on PATH: in a crate of
	-- its own that declares a dependency its code never uses, machete reports
	-- it (machete only reads the sources, nothing is downloaded).
	cmd(
		[=[
		export CARGO_HOME="$(mktemp -d "$PWD/cargo-home.XXXXXX")"
		w="$(mktemp -d "$PWD/crate-test.XXXXXX")"
		mkdir -p "$w/zoi/src"
		printf '[package]\nname = "zoi"\nversion = "0.1.0"\nedition = "2021"\n' > "$w/zoi/Cargo.toml"
		printf 'fn main() {}\n' > "$w/zoi/src/main.rs"
		cd "$w/zoi"
		export PATH="$ROOT/usr/bin:$PATH"
		cargo machete --version | grep -qF "$VER"
		printf '\n[dependencies]\nzoi-unused = "1"\n' >> Cargo.toml
		if cargo machete > machete.txt 2>&1; then
			echo "cargo machete found no unused dependency" >&2
			exit 1
		fi
		grep -q zoi-unused machete.txt
		cd - >/dev/null
		rm -rf "$w" "$CARGO_HOME"
	]=],
		opts
	)
	return true
end

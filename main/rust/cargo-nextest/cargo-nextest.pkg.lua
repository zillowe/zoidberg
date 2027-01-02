local version = ZOI.VERSION or "0.9.155"
local sha512 = "95c20ef29e0c81936d5c600f96de4702ce6f66f69a79c7e0090c2d67717e7027883b400b44d39ce85c65056ce378f3aa018938714e5bafd2469cc4a7195c416d"
-- Upstream publishes no signature. The source is the crates.io crate, pinned by hash; its sha256 matches crates.io's checksum.
-- Built without the self-update feature, as Arch Linux: Zoi updates it.

metadata({
	name = "cargo-nextest",
	repo = "main/rust",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Test runner for Rust that runs each test in a process of its own",
	website = "https://nexte.st/",
	git = "https://github.com/nextest-rs/nextest",
	license = "Apache-2.0 OR MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The nextest contributors",
		website = "https://github.com/nextest-rs/nextest",
	},
	bins = { "cargo-nextest" },
	scope = "system",
	-- Portable: the host provides glibc and the like (their compat tables),
	-- and in user or project scope it goes into the package store.
	scopes = { "system", "user", "project" },
	platforms = { "linux-amd64" },
	types = { "source" },
	tags = { "rust", "cargo", "cli", "testing" },
	sources = {
		{
			url = "https://static.crates.io/crates/cargo-nextest/cargo-nextest-" .. version .. ".crate",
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
	},
}

function prepare()
	-- Crates are fetched into the build directory, so the offline build
	-- below finds them.
	cmd(
		[[
		tar -xf "cargo-nextest-$VER.crate"
		export CARGO_HOME="$PWD/cargo-home"
		cd "cargo-nextest-$VER"
		cargo fetch --locked --target "$(rustc -vV | sed -n 's/host: //p')"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		export CARGO_HOME="$PWD/cargo-home"
		cd "cargo-nextest-$VER"
		cargo build --release --locked --offline --no-default-features --features default-no-update
	]],
		opts
	)
end

function package()
	-- Known once there is a staging area, so not when the recipe is loaded.
	opts.env.DEST = stage_root()
	cmd(
		[[
		cd "cargo-nextest-$VER"
		install -Dm755 target/release/cargo-nextest "$DEST/usr/bin/cargo-nextest"
	]],
		opts
	)
	local src = "cargo-nextest-" .. version
	zlicense(src .. "/LICENSE-MIT")
	zlicense(src .. "/LICENSE-APACHE")
	zdoc(src .. "/README.md")
end

function test()
	-- As Cargo runs it (`cargo nextest`), with the staged binary first on
	-- PATH: it runs the tests of a crate of its own, reports a failing one
	-- with its exit code for that (100).
	cmd(
		[=[
		export CARGO_HOME="$(mktemp -d "$PWD/cargo-home.XXXXXX")"
		w="$(mktemp -d "$PWD/crate-test.XXXXXX")"
		mkdir -p "$w/zoi/src"
		printf '[package]\nname = "zoi"\nversion = "0.1.0"\nedition = "2021"\n' > "$w/zoi/Cargo.toml"
		cat > "$w/zoi/src/lib.rs" <<'EOF'
#[test]
fn good() {}
#[test]
#[ignore]
fn bad() {
    panic!("zoidberg");
}
EOF
		cd "$w/zoi"
		export PATH="$ROOT/usr/bin:$PATH"
		cargo nextest --version | grep -qF "$VER"
		cargo nextest run --offline 2>&1 | tee "$w/log"
		grep -q '1 test run: 1 passed' "$w/log"
		status=0
		cargo nextest run --offline --run-ignored all > "$w/log" 2>&1 || status=$?
		cat "$w/log"
		test "$status" = 100
		grep -q zoidberg "$w/log"
		cd - >/dev/null
		rm -rf "$w" "$CARGO_HOME"
	]=],
		opts
	)
	return true
end

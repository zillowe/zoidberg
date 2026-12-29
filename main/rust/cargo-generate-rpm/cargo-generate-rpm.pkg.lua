local version = ZOI.VERSION or "0.21.1"
local sha512 = "6c21eafe53ae98b54f8ef09674b4732a38504e1da22630a2be43288f258ca4a9f59fdc194079423dabcb7f5a10bcc8a6d5bda715c2bf8047b3137d14e9ee8d54"
-- Upstream publishes no signature. The source is the crates.io crate, pinned by hash; its sha256 matches crates.io's checksum.

metadata({
	name = "cargo-generate-rpm",
	repo = "main/rust",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Cargo plugin that makes RPM packages (.rpm) from Rust projects",
	website = "https://github.com/cat-in-136/cargo-generate-rpm",
	git = "https://github.com/cat-in-136/cargo-generate-rpm",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "cat_in_136 and the cargo-generate-rpm contributors",
		website = "https://github.com/cat-in-136/cargo-generate-rpm",
	},
	bins = { "cargo-generate-rpm" },
	scope = "system",
	-- Portable: the host provides glibc and the like (their compat tables),
	-- and in user or project scope it goes into the package store.
	scopes = { "system", "user", "project" },
	platforms = { "linux-amd64" },
	types = { "source" },
	tags = { "rust", "cargo", "cli", "rpm", "packaging" },
	sources = {
		{
			url = "https://static.crates.io/crates/cargo-generate-rpm/cargo-generate-rpm-" .. version .. ".crate",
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
					"zoi:@core/xz",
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
			"zoi:@core/xz",
			"zoi:@core/zstd",
		},
		optional = {
			"zoi:@main/rpm: finds dependencies with RPM's own find-requires",
		},
	},
	test = {
		required = {
			"zoi:@core/libarchive",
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
		tar -xf "cargo-generate-rpm-$VER.crate"
		export CARGO_HOME="$PWD/cargo-home"
		cd "cargo-generate-rpm-$VER"
		cargo fetch --locked --target "$(rustc -vV | sed -n 's/host: //p')"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		export CARGO_HOME="$PWD/cargo-home"
		cd "cargo-generate-rpm-$VER"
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
		cd "cargo-generate-rpm-$VER"
		install -Dm755 target/release/cargo-generate-rpm "$DEST/usr/bin/cargo-generate-rpm"
	]],
		opts
	)
	local src = "cargo-generate-rpm-" .. version
	zlicense(src .. "/LICENSE")
	zdoc(src .. "/README.md")
end

function test()
	-- As Cargo runs it (`cargo generate-rpm`), with the staged binary first
	-- on PATH: a crate of its own is built and packaged, and bsdtar, which
	-- reads RPM packages, finds the program in it.
	cmd(
		[=[
		export CARGO_HOME="$(mktemp -d "$PWD/cargo-home.XXXXXX")"
		w="$(mktemp -d "$PWD/crate-test.XXXXXX")"
		mkdir -p "$w/zoi/src"
		cat > "$w/zoi/Cargo.toml" <<'EOF'
[package]
name = "zoi-rpm"
version = "0.1.0"
edition = "2021"
description = "A test"
license = "MIT"
[package.metadata.generate-rpm]
assets = [{ source = "target/release/zoi-rpm", dest = "/usr/bin/zoi-rpm", mode = "755" }]
EOF
		printf 'fn main() {}\n' > "$w/zoi/src/main.rs"
		cd "$w/zoi"
		export PATH="$ROOT/usr/bin:$PATH"
		cargo generate-rpm --version | grep -qF "$VER"
		cargo build --release --offline
		for compress in gzip xz zstd; do
			cargo generate-rpm --auto-req disabled --payload-compress "$compress" -o "$w/zoi-$compress.rpm"
			bsdtar -tvf "$w/zoi-$compress.rpm" | grep -q '^-rwxr-xr-x.*usr/bin/zoi-rpm$'
		done
		cd - >/dev/null
		rm -rf "$w" "$CARGO_HOME"
	]=],
		opts
	)
	return true
end

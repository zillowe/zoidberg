local version = ZOI.VERSION or "3.8.0"
local sha512 = "ec65fba46eddfcecb80acae493e0a2a0ab5f7d91c3b310ddcb43c82d1b7e14cfffafa48b468c38921c9af34cf249e6df4ee173ecdf80c3829703d9a4835a34f5"
-- Upstream publishes no signature. The source is the crates.io crate, pinned by hash; its sha256 matches crates.io's checksum.

metadata({
	name = "cargo-deb",
	repo = "main/rust",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Cargo plugin that makes Debian packages (.deb) from Rust projects",
	website = "https://github.com/kornelski/cargo-deb",
	git = "https://github.com/kornelski/cargo-deb",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Kornel Lesiński and the cargo-deb contributors",
		website = "https://github.com/kornelski/cargo-deb",
	},
	bins = { "cargo-deb" },
	scope = "system",
	-- Portable: the host provides glibc and the like (their compat tables),
	-- and in user or project scope it goes into the package store.
	scopes = { "system", "user", "project" },
	platforms = { "linux-amd64" },
	types = { "source" },
	tags = { "rust", "cargo", "cli", "debian", "packaging" },
	sources = {
		{
			url = "https://static.crates.io/crates/cargo-deb/cargo-deb-" .. version .. ".crate",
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
		},
		optional = {
			"zoi:@main/dpkg: finds the packages a program's libraries are in ($auto)",
		},
	},
	test = {
		required = {
			"zoi:@core/binutils",
			"zoi:@core/tar",
			"zoi:@core/xz",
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
		tar -xf "cargo-deb-$VER.crate"
		export CARGO_HOME="$PWD/cargo-home"
		cd "cargo-deb-$VER"
		cargo fetch --locked --target "$(rustc -vV | sed -n 's/host: //p')"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		export CARGO_HOME="$PWD/cargo-home"
		cd "cargo-deb-$VER"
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
		cd "cargo-deb-$VER"
		install -Dm755 target/release/cargo-deb "$DEST/usr/bin/cargo-deb"
	]],
		opts
	)
	local src = "cargo-deb-" .. version
	zlicense(src .. "/LICENSE")
	zdoc(src .. "/README.md")
end

function test()
	-- As Cargo runs it (`cargo deb`), with the staged binary first on PATH:
	-- a crate of its own is built and packaged (without dpkg-shlibdeps),
	-- and the program, its metadata and its mode are in the package.
	cmd(
		[=[
		export CARGO_HOME="$(mktemp -d "$PWD/cargo-home.XXXXXX")"
		w="$(mktemp -d "$PWD/crate-test.XXXXXX")"
		mkdir -p "$w/zoi/src"
		cat > "$w/zoi/Cargo.toml" <<'EOF'
[package]
name = "zoi-deb"
version = "0.1.0"
edition = "2021"
description = "A test"
license = "MIT"
authors = ["Zoi <zoi@example.org>"]
[package.metadata.deb]
depends = ""
EOF
		printf 'fn main() {}\n' > "$w/zoi/src/main.rs"
		cd "$w/zoi"
		export PATH="$ROOT/usr/bin:$PATH"
		cargo deb --version | grep -qF "$VER"
		cargo deb --offline -o "$w/zoi.deb"
		cd "$w"
		ar x zoi.deb
		test "$(cat debian-binary)" = 2.0
		tar -xJOf control.tar.xz ./control | grep -qx 'Package: zoi-deb'
		tar -tvJf data.tar.xz | grep -q '^-rwxr-xr-x.*usr/bin/zoi-deb$'
		cd - >/dev/null
		rm -rf "$w" "$CARGO_HOME"
	]=],
		opts
	)
	return true
end

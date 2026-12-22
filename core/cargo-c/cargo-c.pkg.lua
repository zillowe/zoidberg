local version = ZOI.VERSION or "0.10.28"
-- Upstream publishes no signature. The source is GitHub's archive of the
-- tag and the Cargo.lock attached to the release (the archive has none), as
-- Arch Linux and Alpine Linux use them; the hashes match Alpine Linux's
-- APKBUILD (sha512).
local sha512 =
	"aa584e1cae3bf375747c594574b9504e863499fa04a510658b15aa8340308a6cc7d430796f940fa2dd784ad1d485f8313e689cd26593fe332febbeae38c60119"
local lock_sha512 =
	"7a9155ea936edff2f6b1d88910704ac476413d04baf220dc8e5f864d3eb2ddc34e7564f21919c61f8b7c4d574792e55bf8ed94effea38da45cc70421765b6d46"

-- As Arch Linux builds it: cargo's own crates linked against the system's
-- libcurl, libgit2, libssh2, OpenSSL and SQLite (pkg-config, not the
-- vendored copies). Needed in core to build the C libraries of rav1e and
-- libdovi (core/ffmpeg and core/libplacebo link them).

metadata({
	name = "cargo-c",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Cargo subcommands to build and install C-ABI compatible dynamic and static libraries",
	website = "https://github.com/lu-zero/cargo-c",
	git = "https://github.com/lu-zero/cargo-c",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Luca Barbato and the cargo-c contributors",
		website = "https://github.com/lu-zero/cargo-c",
	},
	bins = { "cargo-capi", "cargo-cbuild", "cargo-cinstall", "cargo-ctest" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "cargo-cbuild", "cargo-cinstall" },
		hints = { dnf = "cargo-c", pacman = "cargo-c", apt = "cargo-c" },
	},
	tags = { "rust", "cargo", "cli", "build-tool", "ffi" },
	sources = {
		{
			url = "https://github.com/lu-zero/cargo-c/archive/v" .. version .. ".tar.gz",
			name = "cargo-c-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
		{
			url = "https://github.com/lu-zero/cargo-c/releases/download/v" .. version .. "/Cargo.lock",
			name = "cargo-c-" .. version .. ".Cargo.lock",
			sha512 = lock_sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/libgit2",
					"zoi:@core/libssh2",
					"zoi:@core/openssl",
					"zoi:@core/pkgconf",
					"zoi:@core/rust",
					"zoi:@core/sqlite",
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/curl",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glibc",
			"zoi:@core/libgit2",
			"zoi:@core/libssh2",
			"zoi:@core/openssl",
			"zoi:@core/rust",
			"zoi:@core/sqlite",
			"zoi:@core/zlib",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = {
	check = true,
	env = {
		VER = version,
		LIBSSH2_SYS_USE_PKG_CONFIG = "1",
		LIBSQLITE3_SYS_USE_PKG_CONFIG = "1",
	},
}

function prepare()
	cmd(
		[[
		cp "cargo-c-$VER.Cargo.lock" "cargo-c-$VER/Cargo.lock"
		export CARGO_HOME="$PWD/cargo-home"
		cd "cargo-c-$VER"
		cargo fetch --locked --target "$(rustc -vV | sed -n 's/host: //p')"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		export CARGO_HOME="$PWD/cargo-home"
		cd "cargo-c-$VER"
		cargo build --release --frozen
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "cargo-c-$VER"
		for b in cargo-capi cargo-cbuild cargo-cinstall cargo-ctest; do
			install -D -m755 "target/release/$b" "$ROOT/usr/bin/$b"
		done
	]],
		opts
	)
	zlicense("cargo-c-" .. version .. "/LICENSE")
end

function test()
	-- Upstream's tests (as Arch Linux's check()), then the staged
	-- subcommands as cargo finds them on PATH, linked to the system
	-- libraries.
	cmd(
		[[
		export CARGO_HOME="$PWD/cargo-home"
		(cd "cargo-c-$VER" && cargo test --frozen)
		PATH="$ROOT/usr/bin:$PATH" cargo cbuild --version | grep -qF "$VER"
		PATH="$ROOT/usr/bin:$PATH" cargo cinstall --help >/dev/null
		readelf -d "$ROOT/usr/bin/cargo-cbuild" | grep -q 'libsqlite3'
	]],
		opts
	)
	return true
end

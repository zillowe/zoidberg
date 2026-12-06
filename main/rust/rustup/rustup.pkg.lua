local version = ZOI.VERSION or "1.29.3"
local sha512 = "e7c31c3f4a63af556ff5b738d4f2c4cb0e3d1560544cb703ad8cc01c63409ee4406137b273142a065bbf6e8c9dc079c6aa445adce1e95bc0090dce8a9f2fb137"
-- Upstream publishes no source tarball or signature. This is GitHub's
-- archive of the 1.29.3 tag, pinned by hash; it matches Arch Linux's
-- sha512sums.

-- As Arch Linux's rustup: built without self-update (Zoi updates it), and
-- cargo, rustc and the other toolchain commands are links to rustup, which
-- runs them from the toolchain rustup installed. That makes it an
-- alternative to @core/rust, not something to install next to it.
metadata({
	name = "rustup",
	repo = "main/rust",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "The Rust toolchain installer",
	website = "https://rust-lang.github.io/rustup/",
	git = "https://github.com/rust-lang/rustup",
	license = "MIT OR Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Rust Project Developers",
		website = "https://github.com/rust-lang/rustup",
	},
	bins = {
		"rustup",
		"cargo",
		"rustc",
		"rustdoc",
		"rust-gdb",
		"rust-lldb",
		"rustfmt",
		"cargo-fmt",
		"cargo-clippy",
		"clippy-driver",
		"cargo-miri",
	},
	-- Matched by package name (Zoi compares names, not @repo/name).
	conflicts = { "rust" },
	scope = "system",
	-- In user and project scope it goes into the package store, behind
	-- Zoi's shims, without the profile scripts.
	scopes = { "system", "user", "project" },
	platforms = { "linux-amd64" },
	types = { "source" },
	-- Not ZoiOS-only: the toolchains it installs are upstream's portable
	-- ones. On other systems the host provides its libraries (the compat
	-- tables of glibc, libgcc, xz and zstd).
	tags = { "rust", "toolchain", "cli" },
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
			"zoi:@core/xz",
			"zoi:@core/zstd",
		},
	},
})

-- The commands rustup answers to, as links to it (Arch Linux's list).
-- rust-analyzer's goes into /usr/lib/rustup/bin instead, so it does not
-- clash with @main/rust/rust-analyzer; the profile scripts put that
-- directory on PATH.
local links = {
	"cargo",
	"rustc",
	"rustdoc",
	"rust-gdb",
	"rust-lldb",
	"rustfmt",
	"cargo-fmt",
	"cargo-clippy",
	"clippy-driver",
	"cargo-miri",
}

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
-- As Arch Linux: the system zstd.
local opts = {
	check = true,
	env = {
		VER = version,
		SHA512 = sha512,
		ZSTD_SYS_USE_PKG_CONFIG = "1",
		LINKS = table.concat(links, " "),
	},
}

function prepare()
	-- Crates are fetched into the build directory, so the offline build
	-- below finds them.
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://github.com/rust-lang/rustup/archive/refs/tags/$VER.tar.gz" \
			-o "rustup-$VER.tar.gz"
		echo "$SHA512  rustup-$VER.tar.gz" | sha512sum -c -
		tar -xf "rustup-$VER.tar.gz"
		export CARGO_HOME="$PWD/cargo-home"
		cd "rustup-$VER"
		cargo fetch --locked --target "$(rustc -vV | sed -n 's/host: //p')"
	]],
		opts
	)
end

function build()
	-- Features as Arch Linux's: rustls for TLS, and no self-update.
	cmd(
		[[
		export CARGO_HOME="$PWD/cargo-home"
		cd "rustup-$VER"
		cargo build --release --locked --offline \
			--no-default-features \
			--features reqwest-rustls-tls --features no-self-update \
			--bin rustup-init
	]],
		opts
	)
end

-- Where the programs go: /usr/bin in system scope; in user (or project)
-- scope the package's store directory, which Zoi puts shims in front of.
local function bin_dir()
	if ZOI.scope == "system" then
		return LOCATION.ROOT .. "/usr/bin"
	end
	return LOCATION.PKGSTORE .. "/bin"
end

function package()
	-- The binary is rustup-init; named rustup it acts as rustup, and named
	-- after a toolchain command it runs that command. The completions come
	-- from the staged binary (with a throwaway RUSTUP_HOME and CARGO_HOME).
	local env = { VER = version, LINKS = opts.env.LINKS, BIN = bin_dir() }
	cmd(
		[[
		cd "rustup-$VER"
		install -Dm755 target/release/rustup-init "$BIN/rustup"
		for link in $LINKS; do
			ln -s rustup "$BIN/$link"
		done

		export RUSTUP_HOME="$PWD/rustup-home" CARGO_HOME="$PWD/cargo-home-completions"
		mkdir -p gen
		"$BIN/rustup" completions bash > gen/rustup
		"$BIN/rustup" completions bash cargo > gen/cargo
		"$BIN/rustup" completions fish > gen/rustup.fish
		"$BIN/rustup" completions zsh > gen/_rustup
		"$BIN/rustup" completions zsh cargo > gen/_cargo
	]],
		{ check = true, env = env }
	)
	-- System scope only: rust-analyzer's link outside /usr/bin, and the
	-- profile scripts that put its directory on PATH.
	if ZOI.scope == "system" then
		cmd(
			[[
			install -d "$ROOT/usr/lib/rustup/bin"
			ln -s /usr/bin/rustup "$ROOT/usr/lib/rustup/bin/rust-analyzer"
			install -Dm644 "$PKGLUADIR/files/rustup.sh" "$ROOT/etc/profile.d/rustup.sh"
			install -Dm644 "$PKGLUADIR/files/rustup.fish" \
				"$ROOT/usr/share/fish/vendor_conf.d/rustup.fish"
		]],
			{ check = true }
		)
	end
	local src = "rustup-" .. version
	zshell(src .. "/gen/rustup", "bash")
	zshell(src .. "/gen/cargo", "bash")
	zshell(src .. "/gen/rustup.fish", "fish")
	zshell(src .. "/gen/_rustup", "zsh")
	zshell(src .. "/gen/_cargo", "zsh")
	zlicense(src .. "/LICENSE-MIT")
	zlicense(src .. "/LICENSE-APACHE")
	zdoc(src .. "/README.md")
end

function test()
	cmd(
		[[
		export RUSTUP_HOME="$PWD/rustup-test-home" CARGO_HOME="$PWD/cargo-test-home"
		"$BIN/rustup" --version
	]],
		{ check = true, env = { BIN = bin_dir() } }
	)
	return true
end

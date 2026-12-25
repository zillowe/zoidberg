local version = ZOI.VERSION or "1.5.1"
local sha256 = "4595a9049928871805149af80f27311fa7c735e3dfe53c91f738e04cddf195f1"
-- The sequoia-sq crate on crates.io (upstream's `cargo publish` of the
-- sequoia-sq/v1.5.1 tag, with its Cargo.lock), pinned by the sha256
-- crates.io's index publishes for it. Upstream signs its git tags (Arch
-- Linux clones them, with Justus Winter's and Neal H. Walfield's keys) but
-- not the crate, and no distribution publishes a hash for 1.5.1's GitLab
-- archive yet.

-- sq, Sequoia-PGP's command-line frontend (Arch Linux's sequoia-sq), built
-- as Arch Linux builds it: the OpenSSL crypto backend in place of the
-- default Nettle one (the other default feature, the DANE client, stays
-- on), its key store over Cap'n Proto and its certificate store in the
-- system SQLite, with the man pages and the bash, zsh and fish completions
-- its build script writes. Arch also runs upstream's tests; they are run in
-- test(), with OpenSSL too: they ask for the Nettle backend, whose bindings
-- (nettle-sys 2) do not build against Nettle 4. The crates are fetched
-- (pinned by Cargo.lock) in prepare(), so the build is offline.

metadata({
	name = "sq",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Command-line frontend for Sequoia, an implementation of OpenPGP",
	website = "https://sequoia-pgp.org/",
	git = "https://gitlab.com/sequoia-pgp/sequoia-sq",
	license = "LGPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Sequoia-PGP contributors",
		website = "https://sequoia-pgp.org/",
	},
	bins = { "sq" },
	scope = "system",
	-- Portable: the host provides glibc, OpenSSL and SQLite (their compat
	-- tables), and in user or project scope it goes into the package store.
	scopes = { "system", "user", "project" },
	platforms = { "linux-amd64" },
	types = { "source" },
	compat = {
		commands = { "sq" },
		hints = { dnf = "sequoia-sq", pacman = "sequoia-sq", apt = "sq" },
	},
	tags = { "rust", "cli", "openpgp", "pgp", "encryption", "security" },
	sources = {
		{
			url = "https://static.crates.io/crates/sequoia-sq/sequoia-sq-" .. version .. ".crate",
			sha256 = sha256,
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
					"zoi:@core/llvm:clang",
					"zoi:@core/openssl",
					"zoi:@core/pkgconf",
					"zoi:@core/rust",
					"zoi:@core/sqlite",
					"zoi:@main/capnproto",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glibc",
			"zoi:@core/openssl",
			"zoi:@core/sqlite",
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
		FEATURES = "crypto-openssl,dane-client",
	},
}

function prepare()
	-- Crates are fetched into the build directory, so the offline build
	-- below finds them.
	cmd(
		[[
		tar -xf "sequoia-sq-$VER.crate"
		export CARGO_HOME="$PWD/cargo-home"
		cd "sequoia-sq-$VER"
		sed -i 's/^\( *\)"crypto-nettle",$/\1"crypto-openssl",/' Cargo.toml
		grep -q '^ *"crypto-openssl",$' Cargo.toml
		cargo fetch --locked --target "$(rustc -vV | sed -n 's/host: //p')"
	]],
		opts
	)
end

function build()
	-- The build script writes the man pages and completions into
	-- ASSET_OUT_DIR (target/man-pages, target/shell-completions).
	cmd(
		[[
		export CARGO_HOME="$PWD/cargo-home"
		cd "sequoia-sq-$VER"
		export ASSET_OUT_DIR="$PWD/target"
		cargo build --release --frozen --no-default-features --features "$FEATURES"
	]],
		opts
	)
end

function package()
	-- Known once there is a staging area, so not when the recipe is loaded.
	opts.env.DEST = stage_root()
	cmd(
		[[
		cd "sequoia-sq-$VER"
		install -Dm755 target/release/sq "$DEST/usr/bin/sq"
		install -dm755 "$DEST/usr/share/man/man1"
		install -m644 target/man-pages/*.1 "$DEST/usr/share/man/man1/"
		# Under the names the shells load them by (zshell links them as
		# they are named).
		cp target/shell-completions/sq.bash target/shell-completions/sq
	]],
		opts
	)

	local src = "sequoia-sq-" .. version
	zshell(src .. "/target/shell-completions/sq", "bash")
	zshell(src .. "/target/shell-completions/_sq", "zsh")
	zshell(src .. "/target/shell-completions/sq.fish", "fish")
	zlicense(src .. "/LICENSE.txt")
end

function test()
	-- Upstream's tests (as Arch's check()), then the staged sq: a key made
	-- in a scratch home is inspected, signs and encrypts a message that
	-- verifies and decrypts back to itself, and the man pages are there.
	cmd(
		[=[
		export CARGO_HOME="$PWD/cargo-home"
		skip=""
		# Root can write into a read-only directory, and into /dev: there sq
		# renames its output over /dev/null (a mount in the build's sandbox)
		# where it copies into it for other users.
		if [ "$(id -u)" = 0 ]; then
			skip="--skip sq_key_generate_overwrite --skip sq_key_generate_dev_null"
		fi
		# The unit tests that run the manual's examples look for sq through
		# this variable, which Cargo sets for integration tests only.
		(cd "sequoia-sq-$VER" && test -x target/release/sq &&
			CARGO_BIN_EXE_sq="$PWD/target/release/sq" ASSET_OUT_DIR="$PWD/target" \
				cargo test --frozen --no-default-features --features "$FEATURES" -- $skip)

		export HOME="$(mktemp -d "$PWD/sq-home.XXXXXX")"
		export SEQUOIA_HOME="$HOME/sq"
		S="$ROOT/usr/bin/sq"
		"$S" version 2>&1 | grep -qF "$VER"
		"$S" key generate --own-key --without-password --userid '<zoi@example.org>' \
			--output "$HOME/key.pgp" --rev-cert "$HOME/key.rev"
		"$S" inspect "$HOME/key.pgp" | grep -qF 'zoi@example.org'
		printf 'zoidberg\n' > "$HOME/msg"
		"$S" encrypt --for-file "$HOME/key.pgp" --signer-file "$HOME/key.pgp" \
			--output "$HOME/msg.pgp" "$HOME/msg"
		test "$("$S" decrypt --recipient-file "$HOME/key.pgp" --signer-file "$HOME/key.pgp" "$HOME/msg.pgp")" = zoidberg
		test -s "$ROOT/usr/share/man/man1/sq.1"
		rm -rf "$HOME"
	]=],
		opts
	)
	return true
end

local version = ZOI.VERSION or "0.27.0"
local sha512 = "1c90374b4a889771faf7889d3eef23ae28b76ca89981d62748bc31ca70aa8ae719b800a86f5b489ca2c7dc6d41f6e9ed06e73f0c7c6d79ba922aa25fc20fb6df"
-- Upstream publishes no signature. Arch Linux clones the v0.27.0 tag; this
-- is GitHub's archive of it, pinned by hash. The hash matches Alpine's
-- APKBUILD (sha512).

metadata({
	name = "bat",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Cat clone with syntax highlighting and git integration",
	website = "https://github.com/sharkdp/bat",
	git = "https://github.com/sharkdp/bat",
	license = "Apache-2.0 OR MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "David Peter and the bat contributors",
		website = "https://github.com/sharkdp/bat",
	},
	bins = { "bat" },
	scope = "system",
	-- Portable: the host provides glibc and the like (their compat tables);
	-- libgit2 and oniguruma, which hosts often have under other library
	-- names, are installed privately where they are missing, and bat finds
	-- them through its RUNPATH. In user or project scope it goes into the
	-- package store.
	scopes = { "system", "user", "project" },
	platforms = { "linux-amd64" },
	types = { "source" },
	tags = { "rust", "cli", "cat", "syntax-highlighting" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/libgit2",
					"zoi:@core/oniguruma",
					"zoi:@core/pkgconf",
					"zoi:@core/rust",
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glibc",
			"zoi:@core/libgit2",
			"zoi:@core/oniguruma",
			"zoi:@core/zlib",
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

-- Where bat finds libraries Zoi installed privately, relative to it (Zoi
-- before 1.31 does not define ZOI.PRIVATE_RPATH).
local private_rpath = ZOI.PRIVATE_RPATH or "$ORIGIN/../lib/zoi-private"

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
-- As Arch Linux: bat links the system libgit2 and oniguruma instead of the
-- copies bundled in libgit2-sys and onig_sys (the build fails rather than
-- falling back to them).
local opts = {
	check = true,
	env = {
		DEST = stage_root(),
		VER = version,
		SHA512 = sha512,
		PRIVATE_RPATH = private_rpath,
		LIBGIT2_NO_VENDOR = "1",
		RUSTONIG_DYNAMIC_LIBONIG = "1",
	},
}

function prepare()
	-- Crates are fetched into the build directory, so the offline build
	-- below finds them.
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://github.com/sharkdp/bat/archive/refs/tags/v$VER.tar.gz" \
			-o "bat-$VER.tar.gz"
		echo "$SHA512  bat-$VER.tar.gz" | sha512sum -c -
		tar -xf "bat-$VER.tar.gz"
		export CARGO_HOME="$PWD/cargo-home"
		cd "bat-$VER"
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
		cd "bat-$VER"
		cargo build --frozen --release
	]],
		opts
	)
end

function package()
	-- bat's build script writes the man page and completions into its
	-- OUT_DIR; they are collected as Arch Linux does, under the names the
	-- shells load them by.
	cmd(
		[[
		cd "bat-$VER"
		install -Dm755 target/release/bat "$DEST/usr/bin/bat"
		mkdir -p gen
		find target/release/build -name bat.1 -type f -exec install -Dm644 {} gen/bat.1 \;
		find target/release/build -name bat.bash -type f -exec install -Dm644 {} gen/bat \;
		find target/release/build -name bat.zsh -type f -exec install -Dm644 {} gen/_bat \;
		find target/release/build -name bat.fish -type f -exec install -Dm644 {} gen/bat.fish \;
	]],
		opts
	)

	local src = "bat-" .. version
	zman(src .. "/gen/bat.1")
	zshell(src .. "/gen/bat", "bash")
	zshell(src .. "/gen/_bat", "zsh")
	zshell(src .. "/gen/bat.fish", "fish")
	zlicense(src .. "/LICENSE-APACHE")
	zlicense(src .. "/LICENSE-MIT")
end

function test()
	cmd([["$ROOT/usr/bin/bat" --version]], opts)
	return true
end

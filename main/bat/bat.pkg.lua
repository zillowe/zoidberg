local version = ZOI.VERSION or "0.26.1"
local sha512 = "4b97c094922a750b61744fb9f54685554577d316074b52f5c9dd864fd3bfc91d9cf2fdc5fb7558aaf5c0277470fa40c551d3b284e989b46c3903442bc970b2f8"
-- Upstream publishes no signature. Arch Linux clones the v0.26.1 tag; this
-- is GitHub's archive of it, pinned by hash. The hash matches Gentoo's
-- Manifest (sha512).

metadata({
	name = "bat",
	repo = "main",
	version = version,
	revision = "1",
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
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "bat" },
		hints = { dnf = "bat", pacman = "bat" },
	},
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

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
-- As Arch Linux: bat links the system libgit2 and oniguruma instead of the
-- copies bundled in libgit2-sys and onig_sys (the build fails rather than
-- falling back to them).
local opts = {
	check = true,
	env = {
		VER = version,
		SHA512 = sha512,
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
		install -Dm755 target/release/bat "$ROOT/usr/bin/bat"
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

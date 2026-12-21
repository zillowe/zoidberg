local version = ZOI.VERSION or "0.27.3"
local sha512 = "85e1c82543b34355d96fef4ebc6bd1e4063b8c16527bb96ea0391312a2f6f3204b90671d4a8ffa153b84bdb5b9294e6ca48ed5e5e89421fb7a92bee9e9257e4d"
-- Upstream publishes no signed release: Arch Linux lists a PGP key (Amaan
-- Qureshi, FCC13F47A6900D64239FF13BE67890ADC4227273, expired in 2024) but
-- upstream publishes no signed release. This is GitHub's archive of the
-- v0.27.3 tag, pinned by hash (no distribution had 0.27.3 when it was
-- recorded; Alpine Linux's 0.27.1 hash is for the same kind of archive).

-- As Arch Linux's tree-sitter pkgbase: `main` is the C library
-- (libtree-sitter, Arch's tree-sitter) and `cli` the command line tool
-- (Arch's tree-sitter-cli), built from the same source.
metadata({
	name = "tree-sitter",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Incremental parsing library",
	website = "https://tree-sitter.github.io/tree-sitter/",
	git = "https://github.com/tree-sitter/tree-sitter",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Max Brunsfeld and the Tree-sitter contributors",
		website = "https://github.com/tree-sitter/tree-sitter",
	},
	sub_bins = {
		cli = { "tree-sitter" },
	},
	provides = { "libtree-sitter.so" },
	-- The CLI links the library statically (Rust crate) and provides no
	-- shared object.
	sub_provides = {
		cli = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	-- The library is ZoiOS-only (installed privately elsewhere, below). The
	-- CLI is portable: it needs only glibc and libgcc, so it works on every
	-- system and in every scope (Zoi 1.32+; older Zoi keeps all of
	-- tree-sitter ZoiOS-only and system-wide).
	zoios = true,
	sub_zoios = { cli = "any" },
	sub_scopes = { cli = { "system", "user", "project" } },
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libtree-sitter.so.0.27" },
			hints = { dnf = "libtree-sitter", pacman = "tree-sitter" },
			-- Where the host lacks it, Zoi (1.31+) installs only its libraries,
			-- privately (lib/zoi-private), for the programs that need them.
			private = true,
		},
	},
	sub_packages = { "main", "cli" },
	main_subs = { "main" },
	tags = { "c", "library", "tree-sitter", "parser" },
	sources = {
		{
			url = "https://github.com/tree-sitter/tree-sitter/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "tree-sitter-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/llvm:clang",
					"zoi:@core/cmake",
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/rust",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
		},
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
				},
			},
			cli = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glibc",
				},
			},
		},
	},
})

-- Where package() stages the CLI: the system root in system scope; in user
-- or project scope the package's store directory (Zoi puts shims in front
-- of the programs there).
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
	env = { VER = version },
}

function prepare()
	-- Crates are fetched into the build directory, so the offline build
	-- below finds them.
	cmd(
		[[
		export CARGO_HOME="$PWD/cargo-home"
		cd "tree-sitter-$VER/crates/cli"
		cargo fetch --locked --target "$(rustc -vV | sed -n 's/host: //p')"
	]],
		opts
	)
end

function build()
	-- Options follow Arch Linux's PKGBUILD: the library with LTO through
	-- CMake, then the CLI and the completions it generates (Arch runs them
	-- with `cargo run`, which runs the same binary).
	cmd(
		[[
		export CARGO_HOME="$PWD/cargo-home"
		cd "tree-sitter-$VER"
		cmake -S . -B build \
			-DCMAKE_INSTALL_PREFIX=/usr \
			-DCMAKE_INSTALL_LIBDIR=lib \
			-DCMAKE_INTERPROCEDURAL_OPTIMIZATION=ON
		cmake --build build

		cd crates/cli
		cargo build --release --locked --offline
		for completion in bash elvish fish nushell zsh; do
			../../target/release/tree-sitter complete --shell "$completion" \
				> "$completion-completions"
		done
	]],
		opts
	)
end

function package(args)
	-- Known once there is a staging area, so not when the recipe is loaded.
	opts.env.DEST = stage_root()
	local sub = (args and args.sub) or "main"
	local src = "tree-sitter-" .. version

	if sub == "main" or sub == "" then
		cmd([[DESTDIR="$ROOT" cmake --install "tree-sitter-$VER/build"]], opts)
	elseif sub == "cli" then
		-- Completions under the names the shells load them by; the Nushell
		-- one goes where Arch Linux puts it (zshell() has no Nushell
		-- target).
		cmd(
			[[
			cd "tree-sitter-$VER"
			install -Dm755 target/release/tree-sitter "$DEST/usr/bin/tree-sitter"
			cd crates/cli
			mkdir -p gen
			cp bash-completions gen/tree-sitter
			cp elvish-completions gen/tree-sitter.elv
			cp fish-completions gen/tree-sitter.fish
			cp zsh-completions gen/_tree-sitter
			install -Dm644 nushell-completions \
				"$DEST/usr/share/nushell/vendor/autoload/tree-sitter.nu"
		]],
			opts
		)
		local gen = src .. "/crates/cli/gen"
		zshell(gen .. "/tree-sitter", "bash")
		zshell(gen .. "/tree-sitter.elv", "elvish")
		zshell(gen .. "/tree-sitter.fish", "fish")
		zshell(gen .. "/_tree-sitter", "zsh")
	end

	-- Every sub-package carries the license.
	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "cli" then
		cmd([["$ROOT/usr/bin/tree-sitter" --version]], opts)
	else
		cmd(
			[[
			test -L "$ROOT/usr/lib/libtree-sitter.so"
			test -f "$ROOT/usr/include/tree_sitter/api.h"
			test -f "$ROOT/usr/lib/pkgconfig/tree-sitter.pc"
		]],
			opts
		)
	end
	return true
end

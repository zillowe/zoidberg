local version = ZOI.VERSION or "2.6.1"
local sh = REQUIRE("sh")
-- Upstream's crate from crates.io, which carries the Cargo.lock that pins
-- every other crate (kache's own library crates included). The hash is the
-- one the crates.io index publishes. Upstream signs only its prebuilt
-- binaries.
local sha256 = "bb06d087383bc9464a93b84c57659b0c17ad84e2c4179abc16fefc5362d93984"

-- kache, a compiler cache for Rust, C, C++ and CUDA that shares identical
-- outputs between worktrees, with its engine (the background process that
-- owns the store) and the clang-cl and cl launchers. Built like upstream's
-- AUR recipe (kache-git), but on the system SQLite and zstd instead of the
-- bundled copies. /usr/lib/kache holds links named after the compilers, as
-- upstream's own Debian and AUR packages install them; like ccache's, the
-- directory does nothing until it is put first in PATH (or `kache init` is
-- run, which sets a user up without it).
-- Upstream's test suite needs exact compiler versions, a C++ toolchain per
-- target and free network ports; test() has kache check itself instead:
-- `kache doctor --probe` compiles, stores and restores a crate.

metadata({
	name = "kache",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Compiler cache for Rust, C, C++ and CUDA that shares outputs between worktrees",
	website = "https://kunobi.ninja/docs/kache",
	git = "https://github.com/kunobi-ninja/kache",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Kunobi and the kache contributors",
		website = "https://github.com/kunobi-ninja/kache",
	},
	bins = { "kache", "kache-cl", "kache-clang-cl", "kache-engine" },
	scope = "system",
	-- The compiler links make it a system package, as ccache.
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	compat = {
		commands = { "kache" },
	},
	tags = { "rust", "cpp", "cli", "compiler", "cache", "development" },
	sources = {
		{
			url = "https://static.crates.io/crates/kache/kache-" .. version .. ".crate",
			sha256 = sha256,
		},
	},
	-- About 600 crates, with fat LTO and one codegen unit.
	ci = {
		tags = {
			["linux-amd64"] = "saas-linux-large-amd64",
			linux = "saas-linux-large-amd64",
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
					"zoi:@core/pkgconf",
					"zoi:@core/rust",
					"zoi:@core/sqlite",
					"zoi:@core/zstd",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/python",
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glibc",
			"zoi:@core/sqlite",
			"zoi:@core/zstd",
		},
		optional = {
			"zoi:@core/gcc: caching C and C++ compilations",
			"zoi:@core/rust: caching Rust compilations",
		},
	},
})

local src = "kache-" .. version

-- The crates in the build directory; the system SQLite and zstd; debug
-- information kept for the debug sub-package. Lints are capped: upstream
-- denies every warning, which a newer Rust adds to.
local build_env = [[
	export CARGO_HOME="$PWD/cargo-home"
	export CARGO_PROFILE_RELEASE_DEBUG=2
	export CARGO_PROFILE_RELEASE_STRIP=false
	export CFLAGS="${CFLAGS:-} -ffat-lto-objects"
	export RUSTFLAGS="${RUSTFLAGS:-} --cap-lints=warn"
	export LIBSQLITE3_SYS_USE_PKG_CONFIG=1
	export ZSTD_SYS_USE_PKG_CONFIG=1
	cd "$SRC"
]]

function prepare()
	sh.run([[tar -xf "$SRC.crate"]], { SRC = src })
	sh.run(build_env .. [[
		cargo fetch --locked --target "$(rustc -vV | sed -n 's/host: //p')"
	]], { SRC = src })
end

function build()
	sh.run(build_env .. [[
		cargo build --frozen --release
		mkdir -p completions
		for shell in bash elvish fish zsh; do
			target/release/kache completions "$shell" > "completions/$shell"
		done
	]], { SRC = src })
end

function package()
	-- Upstream's AUR recipe: the programs, the completions and the links,
	-- which are kache_shims::farm::SHIM_NAMES. The empty marker file has
	-- another kache in PATH skip the directory.
	sh.run(
		[[
		cd "$SRC"
		for f in kache kache-engine kache-clang-cl kache-cl; do
			install -Dm755 "target/release/$f" "$ROOT/usr/bin/$f"
		done
		share="$ROOT/usr/share"
		install -Dm644 completions/bash "$share/bash-completion/completions/kache"
		install -Dm644 completions/elvish "$share/elvish/lib/kache.elv"
		install -Dm644 completions/fish "$share/fish/vendor_completions.d/kache.fish"
		install -Dm644 completions/zsh "$share/zsh/site-functions/_kache"
		install -d "$ROOT/usr/lib/kache"
		for name in cc c++ gcc g++ clang clang++ cargo rustdoc; do
			ln -s /usr/bin/kache "$ROOT/usr/lib/kache/$name"
		done
		install -m644 /dev/null "$ROOT/usr/lib/kache/.kache-shims"
	]],
		{ SRC = src }
	)
	zdoc(src .. "/README.md")
	zlicense(src .. "/LICENSE")
end

function test()
	-- The staged kache compiles a Rust library in an isolated cache, stores
	-- it and restores the same bytes without running rustc again; its
	-- other checks look at the user's setup, which there is none of here.
	-- The links are the ones this version makes itself.
	sh.run(
		[=[
		export HOME="$(mktemp -d "$PWD/kache-home.XXXXXX")"
		K="$ROOT/usr/bin/kache"
		"$K" --version | grep -qF "kache $VER"
		"$K" --json doctor --probe > "$HOME/doctor.json" || true
		python3 -I - "$HOME/doctor.json" <<'PY'
import json, sys
checks = json.load(open(sys.argv[1]))["checks"]
probe, = [c for c in checks if c["label"] == "Cache probe"]
assert probe["pass"], probe
PY
		"$K" init --shims "$HOME/shims" --canonical-only
		diff <(ls -A "$HOME/shims") <(ls -A "$ROOT/usr/lib/kache")
		for f in bash-completion/completions/kache elvish/lib/kache.elv fish/vendor_completions.d/kache.fish zsh/site-functions/_kache; do
			test -s "$ROOT/usr/share/$f"
		done
		rm -rf "$HOME"
	]=],
		{ VER = version }
	)
	return true
end

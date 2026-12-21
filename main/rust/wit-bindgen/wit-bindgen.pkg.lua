local version = ZOI.VERSION or "0.64.1"
-- Upstream publishes no signature (Arch Linux builds the git tag). The
-- source is the crates.io crate of the command line tool
-- (wit-bindgen-cli, the repository's root package, with its Cargo.lock
-- and license files); the hash is crates.io's own published checksum
-- (sha256, the "cksum" of the crates.io index).
local sha256 = "73019b25e1e503bc21f4f83e0a456b77e60530931f5db8f1337bb96e38f008a7"

-- The language binding generator for WebAssembly interface types (WIT):
-- it writes C, C++, Rust, Go, C#, MoonBit, D and Markdown bindings for
-- WIT worlds. @main/wasi-libc's maintainers regenerate its wasip2
-- bindings with it. Built as Arch Linux builds it: the locked
-- dependencies and the default generators. Upstream's tests compile the
-- generated code for WebAssembly targets with toolchains Zoidberg does not
-- ship (wasm32 Rust, TinyGo, .NET, MoonBit); test() generates and checks
-- C and Rust bindings for a small world instead.

metadata({
	name = "wit-bindgen",
	repo = "main/rust",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A language binding generator for WebAssembly interface types",
	website = "https://github.com/bytecodealliance/wit-bindgen",
	git = "https://github.com/bytecodealliance/wit-bindgen",
	license = "Apache-2.0 WITH LLVM-exception OR Apache-2.0 OR MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Bytecode Alliance",
		website = "https://bytecodealliance.org/",
	},
	bins = { "wit-bindgen" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "wit-bindgen" },
		hints = { pacman = "wit-bindgen" },
	},
	tags = { "rust", "cli", "webassembly", "wasi", "code-generation" },
	sources = {
		{
			url = "https://static.crates.io/crates/wit-bindgen-cli/wit-bindgen-cli-" .. version .. ".crate",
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
					"zoi:@core/rust",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glibc",
		},
		optional = {
			-- As Arch Linux's dependency on cargo.
			"zoi:@core/rust:for rustfmt, to format generated Rust bindings (--format)",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function prepare()
	-- Crates are fetched into the build directory, so the offline build
	-- below finds them.
	cmd(
		[[
		tar -xf "wit-bindgen-cli-$VER.crate"
		export CARGO_HOME="$PWD/cargo-home"
		cd "wit-bindgen-cli-$VER"
		cargo fetch --locked --target "$(rustc -vV | sed -n 's/host: //p')"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		export CARGO_HOME="$PWD/cargo-home"
		cd "wit-bindgen-cli-$VER"
		cargo build --release --frozen
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "wit-bindgen-cli-$VER"
		install -Dm755 target/release/wit-bindgen -t "$ROOT/usr/bin"
		install -Dm644 README.md -t "$ROOT/usr/share/doc/wit-bindgen"
	]],
		opts
	)
	local src = "wit-bindgen-cli-" .. version
	for _, f in ipairs({ "LICENSE-APACHE", "LICENSE-Apache-2.0_WITH_LLVM-exception", "LICENSE-MIT" }) do
		zlicense(src .. "/" .. f)
	end
end

function test()
	-- The staged tool writes C bindings (header, glue code and the
	-- component type object) and Rust bindings for a world that imports a
	-- function and exports another.
	cmd(
		[[
		wb="$ROOT/usr/bin/wit-bindgen"
		"$wb" --version | grep -qF "$VER"
		w="$(mktemp -d "$PWD/wit-test.XXXXXX")"
		cat > "$w/zoi.wit" <<'EOF'
package zoi:berg;

world berg {
  import revision: func() -> u32;
  export greet: func(name: string) -> string;
}
EOF
		"$wb" c --out-dir "$w/c" "$w/zoi.wit"
		test -s "$w/c/berg.c"
		test -s "$w/c/berg_component_type.o"
		grep -q 'berg_revision' "$w/c/berg.h"
		grep -q 'exports_berg_greet' "$w/c/berg.h"
		"$wb" rust --out-dir "$w/rust" "$w/zoi.wit"
		grep -q 'fn greet' "$w/rust/berg.rs"
		rm -rf "$w"
	]],
		opts
	)
	return true
end

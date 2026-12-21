local version = ZOI.VERSION or "0.5.31"
-- Upstream publishes no signature (Arch Linux builds the git tag). The
-- source is the crates.io crate (the repository's root package, with its
-- Cargo.lock and license files); the hash is crates.io's own published
-- checksum (sha256, the "cksum" of the crates.io index).
local sha256 = "d75c7a8c623cc40d44879367538a1f92c1d7dfab53baffc668c474271d1dfca5"

-- The linker for WebAssembly components (wasm32-wasip2): it runs wasm-ld
-- (@core/llvm:lld) and turns the core module into a component. Clang uses
-- it as the linker of its wasm32-wasip2 target, and @main/wasi-libc links
-- its wasip2 libc.so with it. Built as Arch Linux builds it: the locked
-- dependencies, LTO and one codegen unit, with its README. As Arch, the
-- WASI preview 1 adapters it embeds come from their crate
-- (wasi-preview1-component-adapter-provider, WebAssembly modules that
-- Wasmtime builds and publishes): prebuilt components under the
-- guidelines' section 3.4, accepted because rebuilding them needs a
-- wasm32 Rust target that @core/rust does not ship. Upstream's tests compile Rust programs
-- for wasm32-wasip1, a target @core/rust does not ship (Arch Linux's
-- rust-wasm): test() links a small module with the staged tool instead.

metadata({
	name = "wasm-component-ld",
	repo = "main/rust",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Command line linker for creating WebAssembly components",
	website = "https://github.com/bytecodealliance/wasm-component-ld",
	git = "https://github.com/bytecodealliance/wasm-component-ld",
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
	bins = { "wasm-component-ld" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "wasm-component-ld" },
		hints = { pacman = "wasm-component-ld" },
	},
	tags = { "rust", "cli", "webassembly", "wasi", "linker" },
	sources = {
		{
			url = "https://static.crates.io/crates/wasm-component-ld/wasm-component-ld-" .. version .. ".crate",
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
			-- wasm-ld, which it runs
			"zoi:@core/llvm:lld",
		},
	},
	test = {
		required = {
			"zoi:@core/llvm:clang",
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
		tar -xf "wasm-component-ld-$VER.crate"
		export CARGO_HOME="$PWD/cargo-home"
		cd "wasm-component-ld-$VER"
		cargo fetch --locked --target "$(rustc -vV | sed -n 's/host: //p')"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		export CARGO_HOME="$PWD/cargo-home"
		export CARGO_PROFILE_RELEASE_LTO=true CARGO_PROFILE_RELEASE_CODEGEN_UNITS=1
		cd "wasm-component-ld-$VER"
		cargo build --release --frozen
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "wasm-component-ld-$VER"
		install -Dm755 target/release/wasm-component-ld -t "$ROOT/usr/bin"
		install -Dm644 README.md -t "$ROOT/usr/share/doc/wasm-component-ld"
	]],
		opts
	)
	local src = "wasm-component-ld-" .. version
	for _, f in ipairs({ "LICENSE-APACHE", "LICENSE-Apache-2.0_WITH_LLVM-exception", "LICENSE-MIT" }) do
		zlicense(src .. "/" .. f)
	end
end

function test()
	-- The staged linker links a C object (Clang, for wasm32) through
	-- wasm-ld into a core module, and into a component by default (a
	-- component's preamble is "\0asm" with layer 1: 0d 00 01 00).
	cmd(
		[[
		ld="$ROOT/usr/bin/wasm-component-ld"
		"$ld" --version | grep -qF "$VER"
		w="$(mktemp -d "$PWD/wcl-test.XXXXXX")"
		printf 'int zoi(void) { return 34; }\n' > "$w/t.c"
		clang --target=wasm32-unknown-unknown -O2 -c "$w/t.c" -o "$w/t.o"
		"$ld" --skip-wit-component --no-entry --export=zoi "$w/t.o" -o "$w/core.wasm"
		head -c 8 "$w/core.wasm" | od -An -tx1 | tr -d ' \n' | grep -qx '0061736d01000000'
		"$ld" --no-entry "$w/t.o" -o "$w/component.wasm"
		head -c 8 "$w/component.wasm" | od -An -tx1 | tr -d ' \n' | grep -qx '0061736d0d000100'
		rm -rf "$w"
	]],
		opts
	)
	return true
end

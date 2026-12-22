local version = ZOI.VERSION or "0.16.3"
-- Upstream publishes no signature (Arch Linux builds the git tag). The
-- source is the crates.io crate of the command line tool (wkg, with its
-- Cargo.lock); the hash is crates.io's own published checksum (sha256, the
-- "cksum" of the crates.io index).
local sha256 = "3a067f38a181756ed5c9782380fe210c72c9c2cc8905f66a1254a7b4dcad6eb0"

-- wkg, the tool of wasm-pkg-tools: it fetches WIT packages and
-- WebAssembly components from registries (OCI and warg), builds and
-- publishes WIT packages. @main/wasi-libc's maintainers fetch its WASI WIT
-- definitions with it. Built as Arch Linux builds it: the locked
-- dependencies, the wkg binary only. Upstream's tests run registries in
-- containers; test() builds a local WIT package with the staged tool
-- instead (nothing is downloaded).

metadata({
	name = "wasm-pkg-tools",
	repo = "main/rust",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Tools to package up WebAssembly components",
	website = "https://github.com/bytecodealliance/wasm-pkg-tools",
	git = "https://github.com/bytecodealliance/wasm-pkg-tools",
	license = "Apache-2.0 WITH LLVM-exception",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Bytecode Alliance",
		website = "https://bytecodealliance.org/",
	},
	bins = { "wkg" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "wkg" },
		hints = { pacman = "wasm-pkg-tools" },
	},
	tags = { "rust", "cli", "webassembly", "wasi", "package-manager" },
	sources = {
		{
			url = "https://static.crates.io/crates/wkg/wkg-" .. version .. ".crate",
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
		tar -xf "wkg-$VER.crate"
		export CARGO_HOME="$PWD/cargo-home"
		cd "wkg-$VER"
		cargo fetch --locked --target "$(rustc -vV | sed -n 's/host: //p')"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		export CARGO_HOME="$PWD/cargo-home"
		cd "wkg-$VER"
		cargo build --release --frozen
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "wkg-$VER"
		install -Dm755 target/release/wkg -t "$ROOT/usr/bin"
		install -Dm644 README.md -t "$ROOT/usr/share/doc/wasm-pkg-tools"
	]],
		opts
	)
	-- The crate has no license file: this is the repository's LICENSE at
	-- the v0.16.3 tag.
	zlicense("${pkgluadir}/files/LICENSE", "LICENSE")
end

function test()
	-- The staged wkg builds a WIT package with no dependencies into its
	-- WebAssembly encoding (a component: "\0asm", layer 1), with an empty
	-- configuration, so no registry is asked.
	cmd(
		[[
		"$ROOT/usr/bin/wkg" --version | grep -qF "$VER"
		w="$(mktemp -d "$PWD/wkg-test.XXXXXX")"
		export HOME="$w/home" XDG_CONFIG_HOME="$w/config" XDG_CACHE_HOME="$w/cache"
		mkdir -p "$HOME" "$w/pkg/wit"
		cat > "$w/pkg/wit/berg.wit" <<'EOF'
package zoi:berg@1.0.0;

interface revision {
  get: func() -> u32;
}

world berg {
  export revision;
}
EOF
		cd "$w/pkg"
		"$ROOT/usr/bin/wkg" wit build -o berg.wasm
		head -c 8 berg.wasm | od -An -tx1 | tr -d ' \n' | grep -qx '0061736d0d000100'
		cd - >/dev/null
		rm -rf "$w"
	]],
		opts
	)
	return true
end

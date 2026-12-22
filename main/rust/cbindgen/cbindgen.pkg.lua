local version = ZOI.VERSION or "0.29.4"
-- Upstream publishes no signature; this is GitHub's archive of the tag. The
-- hash matches Alpine Linux's APKBUILD (sha512).
local sha512 =
	"c2b22a094c4caf993b03ea712eb1c5c057254615aca9d657eb9e768458f1aa35390aba49a86a54d4bf8fde7e17422a3c1107661e880d50e23a3d6082e549b3bf"

-- As Arch Linux: cbindgen built with the locked dependencies, LTO and one
-- codegen unit, with its documentation. Mesa (NVK) and Firefox use it to
-- generate C headers from Rust code. Upstream's test suite compiles its
-- output with C, C++ and Cython (and needs a nightly feature); test()
-- checks the staged tool on a small crate instead.

metadata({
	name = "cbindgen",
	repo = "main/rust",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A tool for generating C bindings to Rust code",
	website = "https://github.com/mozilla/cbindgen",
	git = "https://github.com/mozilla/cbindgen",
	license = "MPL-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Mozilla and the cbindgen contributors",
		website = "https://github.com/mozilla/cbindgen",
	},
	bins = { "cbindgen" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "cbindgen" },
		hints = { dnf = "cbindgen", pacman = "cbindgen", apt = "cbindgen" },
	},
	tags = { "rust", "cli", "build-tool", "ffi" },
	sources = {
		{
			url = "https://github.com/mozilla/cbindgen/archive/refs/tags/" .. version .. ".tar.gz",
			name = "cbindgen-" .. version .. ".tar.gz",
			sha512 = sha512,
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
	cmd(
		[[
		export CARGO_HOME="$PWD/cargo-home"
		cd "cbindgen-$VER"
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
		cd "cbindgen-$VER"
		cargo build --release --frozen
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "cbindgen-$VER"
		install -Dm755 target/release/cbindgen -t "$ROOT/usr/bin"
		install -Dm644 CHANGES README.md docs.md internals.md -t "$ROOT/usr/share/doc/cbindgen"
	]],
		opts
	)
	zlicense("cbindgen-" .. version .. "/LICENSE")
end

function test()
	-- The staged cbindgen writes a C header for a crate's exported struct
	-- and function, and a C compiler accepts it.
	cmd(
		[[
		"$ROOT/usr/bin/cbindgen" --version | grep -qF "$VER"
		w="$(mktemp -d "$PWD/cbindgen-test.XXXXXX")"
		mkdir -p "$w/src"
		printf '[package]\nname = "zoi"\nversion = "0.1.0"\nedition = "2021"\n\n[lib]\ncrate-type = ["cdylib"]\n' > "$w/Cargo.toml"
		cat > "$w/src/lib.rs" <<'EOF'
#[repr(C)]
pub struct Berg {
    pub revision: u32,
}

#[no_mangle]
pub extern "C" fn berg_revision(b: *const Berg) -> u32 {
    unsafe { (*b).revision }
}
EOF
		"$ROOT/usr/bin/cbindgen" --lang c --crate zoi -o "$w/zoi.h" "$w"
		grep -q 'typedef struct Berg' "$w/zoi.h"
		grep -q 'uint32_t berg_revision(const struct Berg \*b);' "$w/zoi.h"
		printf '#include "zoi.h"\nint main(void) { Berg b = { 1 }; (void)b; return 0; }\n' > "$w/t.c"
		cc -c -I"$w" "$w/t.c" -o "$w/t.o"
		rm -rf "$w"
	]],
		opts
	)
	return true
end

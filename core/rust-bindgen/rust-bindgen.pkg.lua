local version = ZOI.VERSION or "0.73.2"
-- Upstream publishes no signature; this is GitHub's archive of the tag, as
-- Arch Linux uses it. The hash matches Arch Linux's PKGBUILD and Gentoo's
-- Manifest.
local sha512 = "1e783d5e939f58572710131075746ca5a1e5d441dc9463d517c33c2c01a43990f9ceaee5ffbbdb8c0b8614177c3acee19c4feb21188e5303adf28734aa51b259"

metadata({
	name = "rust-bindgen",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Automatically generates Rust FFI bindings to C (and some C++) libraries",
	website = "https://rust-lang.github.io/rust-bindgen",
	git = "https://github.com/rust-lang/rust-bindgen",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The rust-bindgen developers",
		website = "https://github.com/rust-lang/rust-bindgen",
	},
	bins = { "bindgen" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "bindgen" },
		hints = { dnf = "bindgen-cli", pacman = "rust-bindgen" },
	},
	tags = { "rust", "cli", "build-tool", "ffi" },
	sources = {
		{
			url = "https://github.com/rust-lang/rust-bindgen/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "rust-bindgen-" .. version .. ".tar.gz",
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
					"zoi:@core/curl",
					"zoi:@core/rust",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glibc",
			-- libclang, which bindgen loads at run time.
			"zoi:@core/llvm:clang",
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
		cd "rust-bindgen-$VER"
		cargo fetch --locked --target "$(rustc -vV | sed -n 's/host: //p')"
	]],
		opts
	)
end

function build()
	-- As Arch Linux: an LTO build, and the shell completions it generates.
	cmd(
		[[
		export CARGO_HOME="$PWD/cargo-home"
		export CARGO_PROFILE_RELEASE_LTO=true CARGO_PROFILE_RELEASE_CODEGEN_UNITS=1
		cd "rust-bindgen-$VER"
		cargo build --release --frozen
		mkdir -p completions
		for shell in bash fish zsh; do
			target/release/bindgen --generate-shell-completions "$shell" > "completions/bindgen.$shell"
		done
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "rust-bindgen-$VER"
		install -D -m755 target/release/bindgen "$ROOT/usr/bin/bindgen"
		install -D -m644 README.md "$ROOT/usr/share/doc/rust-bindgen/README.md"
		install -D -m644 completions/bindgen.bash "$ROOT/usr/share/bash-completion/completions/bindgen"
		install -D -m644 completions/bindgen.zsh "$ROOT/usr/share/zsh/site-functions/_bindgen"
		install -D -m644 completions/bindgen.fish "$ROOT/usr/share/fish/vendor_completions.d/bindgen.fish"
	]],
		opts
	)
	local src = "rust-bindgen-" .. version
	zlicense(src .. "/LICENSE")
end

function test()
	-- The staged bindgen (through libclang) turns a C header into Rust
	-- bindings: the struct and the function declaration. The completions
	-- it generated are installed.
	cmd(
		[[
		"$ROOT/usr/bin/bindgen" --version | grep -qF "$VER"
		w="$(mktemp -d "$PWD/bindgen-test.XXXXXX")"
		printf 'struct zoi { int revision; };\nint berg(const struct zoi *z);\n' > "$w/zoi.h"
		"$ROOT/usr/bin/bindgen" "$w/zoi.h" -o "$w/zoi.rs"
		grep -q 'pub struct zoi' "$w/zoi.rs"
		grep -q 'pub revision: ::std::os::raw::c_int' "$w/zoi.rs"
		grep -q 'pub fn berg' "$w/zoi.rs"
		test -s "$ROOT/usr/share/bash-completion/completions/bindgen"
		test -s "$ROOT/usr/share/zsh/site-functions/_bindgen"
		test -s "$ROOT/usr/share/fish/vendor_completions.d/bindgen.fish"
		rm -rf "$w"
	]],
		opts
	)
	return true
end

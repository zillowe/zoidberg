-- Release channels (Zoidberg guidelines, 2.4). stable is pinned by hash;
-- nightly (nightly-YYYY-MM-DD) is checked against the .sha256 file upstream
-- publishes next to its source tarball (guidelines, 5.3), as a new nightly
-- appears every day.
local stable_version = "1.100.1"
local nightly_version = "nightly-2026-12-06"
local once = REQUIRE("once")
local version = ZOI.VERSION or stable_version
local nightly_date = version:match("^nightly%-(%d%d%d%d%-%d%d%-%d%d)$")
local src_dir = nightly_date and "rustc-nightly-src" or ("rustc-" .. version .. "-src")
-- The hash matches Gentoo's Manifest and Alpine Linux's APKBUILD.
local sha512 = "5d9655dca74f5aac56221bfaf3510b23568b734b7e619114af2adaaeecec904066aa9bb11a1ccbd292cdb736a1c50e6c70761373b47e35311a25196341c86183"
-- The LLVM sources Rust builds its profiler runtime from, as Arch Linux
-- does: exactly the release @core/llvm is built from (same hash as there),
-- so the runtime matches the system's LLVM tools.
local llvm_version = "23.1.8"
local llvm_sha512 = "373ab6cede3e9a41aed94eb49fb67ab9baf7d800ef911a78a71e81bad8baffa17f1606f3f7acacf9f2bf3d0a977d04b999530e8124527757e22356953be9ecbe"

-- Upstream signs releases (the Rust release signing key,
-- 108F66205EAEB0AAA8DD5E1C85AB96E6FA1BE5FE; listed as a valid key by Arch
-- Linux), but the key is bound only with SHA-1 self-signatures, which Zoi's
-- verifier (Sequoia's standard policy) rejects. The pinned hash, checked as
-- above, is the trust anchor.

-- Dependents: in core, zoi, gcc, git, linux, systemd, nodejs, maturin,
-- python/cryptography, rust-bindgen, ruby, dracut, just, tree-sitter,
-- thin-provisioning-tools and zram-generator; the cargo-built tools in
-- extra, main and zillowe (ripgrep, fd, bat, starship, zellij...); and
-- rust:src (rust-analyzer). The split and install layout are Arch's.
metadata({
	name = "rust",
	repo = "core",
	-- The version being built or installed (ZOI.VERSION, the stable channel
	-- by default): installing an archive reads it from here.
	version = version,
	versions = { stable = stable_version, nightly = nightly_version },
	revision = "3",
	-- No link-time optimisation, as Arch Linux (options=(!lto)).
	build_flags = {
		cflags = { remove = { "-flto=auto", "-ffat-lto-objects" } },
		ldflags = { remove = { "-flto=auto" } },
	},
	description = "Systems programming language focused on safety, speed and concurrency",
	website = "https://www.rust-lang.org/",
	git = "https://github.com/rust-lang/rust",
	license = "Apache-2.0 OR MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Rust Project Developers",
		website = "https://www.rust-lang.org/",
	},
	bins = {
		"cargo",
		"cargo-clippy",
		"cargo-fmt",
		"clippy-driver",
		"rust-gdb",
		"rust-gdbgui",
		"rust-lldb",
		"rustc",
		"rustdoc",
		"rustfmt",
	},
	sub_bins = { src = {}, dev = {} },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	ci = {
		tags = {
			["linux-amd64"] = "saas-linux-xlarge-amd64",
			linux = "saas-linux-xlarge-amd64",
		},
	},
	types = { "source" },
	quiet = { "build" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			commands = { "rustc" },
			hints = { dnf = "rust", pacman = "rust" },
			-- Upstream's toolchains, stable or nightly, which run anywhere.
			instead = "@main/rust/rustup",
		},
	},
	-- Arch Linux's rust, rust-src and rustc-dev. Arch's other targets
	-- (rust-musl, rust-wasm, lib32-rust-libs, rust-aarch64-*) are not built.
	sub_packages = { "main", "src", "dev" },
	main_subs = { "main" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/llvm:clang",
					"zoi:@core/cmake",
					"zoi:@core/llvm:compiler-rt",
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/libffi",
					"zoi:@core/libgit2",
					"zoi:@core/libssh2",
					"zoi:@core/llvm:lld",
					"zoi:@core/llvm",
					"zoi:@core/ninja",
					"zoi:@core/openssl",
					"zoi:@core/patch",
					"zoi:@core/perl",
					"zoi:@core/python",
					"zoi:@core/sqlite",
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/libgit2",
					"zoi:@core/libssh2",
					"zoi:@core/llvm",
					"zoi:@core/llvm:compiler-rt",
					"zoi:@core/llvm:libs",
					"zoi:@core/llvm:lld",
					"zoi:@core/openssl",
					"zoi:@core/sqlite",
					"zoi:@core/zlib",
				},
			},
			src = {
				required = {
					"zoi:@core/rust",
				},
			},
			dev = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glibc",
					"zoi:@core/rust",
				},
			},
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = {
	check = true,
	env = {
		VER = version,
		SHA512 = sha512,
		LLVM_VER = llvm_version,
		LLVM_SHA512 = llvm_sha512,
		SRC = src_dir,
		DATE = nightly_date or "",
		-- What `rustc --version` must report.
		EXPECT = nightly_date and "-nightly (" or ("rustc " .. version),
	},
}

function prepare()
	-- Downloaded, verified and unpacked once, for the three sub-packages'
	-- runs.
	once.run("prepared", function()
		cmd(
			[[
			if [ -n "$DATE" ]; then
				base="https://static.rust-lang.org/dist/$DATE"
				curl -sSfL --retry 3 --retry-all-errors "$base/$SRC.tar.xz" -o "$SRC.tar.xz"
				curl -sSfL --retry 3 --retry-all-errors "$base/$SRC.tar.xz.sha256" -o "$SRC.tar.xz.sha256"
				sha256sum -c "$SRC.tar.xz.sha256"
			else
				curl -sSfL --retry 3 --retry-all-errors "https://static.rust-lang.org/dist/$SRC.tar.xz" -o "$SRC.tar.xz"
				echo "$SHA512  $SRC.tar.xz" | sha512sum -c -
			fi
			curl -sSfL --retry 3 --retry-all-errors \
				"https://github.com/llvm/llvm-project/releases/download/llvmorg-$LLVM_VER/llvm-project-$LLVM_VER.src.tar.xz" \
				-o "llvm-project-$LLVM_VER.src.tar.xz"
			echo "$LLVM_SHA512  llvm-project-$LLVM_VER.src.tar.xz" | sha512sum -c -
		]],
			opts
		)
		-- Arch Linux's patches (system stage0, LLVM targets, lld, linkers and
		-- library directories), the LLVM sources in place of the bundled
		-- submodule, and the build configuration.
		cmd(
			[[
			tar -xf "$SRC.tar.xz"
			tar -xf "llvm-project-$LLVM_VER.src.tar.xz"
			cd "$SRC"
			for p in "$PKGLUADIR"/patches/*.patch; do
				# Only for a system stage0 compiler, see bootstrap.toml.
				case "$p" in
				*/0003-bootstrap-workaround-for-system-stage0.patch) continue ;;
				esac
				# A nightly variant where the stable patch no longer applies.
				n="$PKGLUADIR/patches/nightly/${p##*/}"
				if [ -n "$DATE" ] && [ -f "$n" ]; then
					p="$n"
				fi
				patch -Np1 -i "$p"
			done
			rm -rf src/llvm-project
			ln -sr "../llvm-project-$LLVM_VER.src" src/llvm-project
			clangdir="$(clang -print-resource-dir)"
			sed -e "s|%description%|Parlex Linux rust $VER|g" \
				-e "s|%clangdir%|$clangdir|g" \
				"$PKGLUADIR/files/bootstrap.toml" > bootstrap.toml
			# The nightly channel: nightly features, and `-nightly` in the version.
			if [ -n "$DATE" ]; then
				sed -i 's/^channel = "stable"$/channel = "nightly"/' bootstrap.toml
				grep -qx 'channel = "nightly"' bootstrap.toml
			fi
		]],
			opts
		)
	end)
end

function build()
	-- As Arch Linux, except that Arch first builds an instrumented compiler
	-- to optimize rustc with profile data (PGO), which more than doubles
	-- the build time. RUSTFLAGS keeps Zoi's default
	-- (-Cforce-frame-pointers=yes), which Arch's makepkg sets alike for its
	-- bootstrap; bootstrap.toml asks for frame pointers too. Built once,
	-- for the three sub-packages' runs.
	once.run("built", function()
		cmd(
			[[
			cd "$SRC"
			export LIBGIT2_NO_VENDOR=1
			export LIBSSH2_SYS_USE_PKG_CONFIG=1
			export LIBSQLITE3_SYS_USE_PKG_CONFIG=1
			export RUST_BACKTRACE=1
			unset CFLAGS CXXFLAGS LDFLAGS
			host=x86_64-unknown-linux-gnu
			DESTDIR="$BUILD_DIR/dest-rust" python ./x.py install -j "$(nproc)"

			cd "$BUILD_DIR/dest-rust"
			rm -v etc/target-spec-json-schema.json
			rm -v usr/lib/rustlib/components usr/lib/rustlib/install.log \
				usr/lib/rustlib/rust-installer-version usr/lib/rustlib/uninstall.sh
			rm -v usr/lib/rustlib/manifest-*
			# The license files, collected (the Apache text is the same in all).
			ldir=usr/share/licenses/rust
			mkdir -p "$ldir"
			for f in usr/share/doc/*/COPYRIGHT* usr/share/doc/*/LICENSE*; do
				[ -e "$f" ] || continue
				d="${f%/*}"
				case $f in
					*/LICENSE-APACHE) rm -v "$f" ;;
					*) mv -v "$f" "$ldir/${f##*/}.${d##*/}" ;;
				esac
				rmdir -p --ignore-fail-on-non-empty "$d"
			done

			# rust-lld and rust-objcopy are the system LLVM tools.
			mkdir -pv "usr/lib/rustlib/$host/bin/gcc-ld"
			ln -srvf usr/bin/lld "usr/lib/rustlib/$host/bin/rust-lld"
			ln -srvf usr/bin/llvm-objcopy "usr/lib/rustlib/$host/bin/rust-objcopy"
			for l in ld.lld ld64.lld lld-link wasm-ld; do
				ln -srvf "usr/bin/$l" "usr/lib/rustlib/$host/bin/gcc-ld/$l"
			done

			# The compiler libraries go to the dev sub-package, the standard
			# library sources to src.
			pick() {
				p="$1"; shift
				for f in "$@"; do
					[ -e "$f" ] || [ -L "$f" ] || continue
					d="$BUILD_DIR/dest-$p/$f"
					mkdir -p "$(dirname "$d")"
					mv "$f" "$d"
					rmdir -p --ignore-fail-on-non-empty "$(dirname "$f")"
				done
			}
			for f in usr/lib/rustlib/$host/lib/*.so; do
				if [ -e "usr/lib/${f##*/}" ] || [ -e "${f%.so}.rlib" ]; then
					ln -srvft usr/lib "$f"
				else
					pick dev "$f"
				fi
			done
			for f in usr/lib/rustlib/$host/lib/*.rlib; do
				[ -e "${f%.rlib}.rmeta" ] || pick dev "$f"
			done
			for f in usr/lib/rustlib/$host/lib/*.rmeta; do
				[ -e "${f%.rmeta}.rlib" ] || pick dev "$f"
			done
			pick src usr/lib/rustlib/src usr/lib/rustlib/rustc-src
		]],
			opts
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"
	if sub == "" then
		sub = "main"
	end
	cmd(
		[[
		case "$SUB" in
			main) cp -a "$BUILD_DIR"/dest-rust/. "$ROOT/" ;;
			src) cp -a "$BUILD_DIR"/dest-src/. "$ROOT/" ;;
			dev)
				cp -a "$BUILD_DIR"/dest-dev/. "$ROOT/"
				cd "$ROOT"
				ln -srvft usr/lib usr/lib/rustlib/*/lib/*.so
				;;
		esac
	]],
		{ check = true, env = { SUB = sub } }
	)
	local src = src_dir
	zlicense(src .. "/COPYRIGHT")
	zlicense(src .. "/LICENSE-MIT")
	zlicense(src .. "/LICENSE-APACHE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "src" then
		cmd([[test -f "$ROOT/usr/lib/rustlib/src/rust/library/std/src/lib.rs"]], { check = true })
		return true
	elseif sub == "dev" then
		cmd([[find "$ROOT/usr/lib/rustlib" -name "*.rmeta" | grep -q .]], { check = true })
		return true
	end
	-- Arch Linux runs no tests. Part of upstream's suite, from the build
	-- tree with the stage-2 compiler just built: the alloc library's unit
	-- and integration tests (the whole x.py test does not fit the CI job
	-- with the build). Then the staged toolchain, offline: cargo builds,
	-- runs and tests a small crate with the staged rustc and standard
	-- library, rustfmt checks it and clippy lints it.
	cmd(
		[[
		(
			cd "$SRC"
			export LIBGIT2_NO_VENDOR=1 LIBSSH2_SYS_USE_PKG_CONFIG=1 LIBSQLITE3_SYS_USE_PKG_CONFIG=1
			unset CFLAGS CXXFLAGS LDFLAGS
			python ./x.py test --stage 2 library/alloc --no-doc -j "$(nproc)"
		)
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		B="$ROOT/usr/bin"
		"$B/rustc" --version | grep -qF -e "$EXPECT"
		"$B/cargo" --version | grep -qF cargo
		w="$(mktemp -d "$PWD/rust-test.XXXXXX")"
		export CARGO_HOME="$w/cargo-home" CARGO_TARGET_DIR="$w/target"
		export RUSTC="$B/rustc" RUSTDOC="$B/rustdoc" PATH="$B:$PATH"
		mkdir -p "$w/zoi/src"
		cat > "$w/zoi/Cargo.toml" <<'TOML'
[package]
name = "zoi-test"
version = "0.1.0"
edition = "2024"
TOML
		cat > "$w/zoi/src/main.rs" <<'RS'
use std::collections::BTreeMap;

fn tally(words: &str) -> BTreeMap<&str, usize> {
    let mut m = BTreeMap::new();
    for w in words.split_whitespace() {
        *m.entry(w).or_insert(0) += 1;
    }
    m
}

fn main() {
    let t = std::thread::spawn(|| tally("zoi berg zoi"));
    let m = t.join().unwrap();
    println!("{:?}", m);
}

#[cfg(test)]
mod tests {
    #[test]
    fn counts() {
        assert_eq!(super::tally("a b a")["a"], 2);
    }
}
RS
		cd "$w/zoi"
		cargo build --offline --release
		test "$(./../target/release/zoi-test)" = '{"berg": 1, "zoi": 2}'
		cargo test --offline --release 2>&1 | grep -q 'test result: ok. 1 passed'
		"$B/rustfmt" --check --edition 2024 src/main.rs
		cargo clippy --offline -- -D warnings
		cd - >/dev/null
		rm -rf "$w"
	]],
		opts
	)
	return true
end

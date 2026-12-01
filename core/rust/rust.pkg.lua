local version = ZOI.VERSION or "1.100.0"
-- The hash matches Gentoo's Manifest and Alpine Linux's APKBUILD. The
-- release is also signed; the signature is verified below.
local sha512 = "35b8ad7f6449d5c68de483d989043e8297fa29b37e6a448ef710d1b4e8f92bc0dd21704a1c924344cf721f1b2f8010fff2b64368d507cffc7cd2b11f2f56c12b"
-- The Rust release signing key; listed as a valid key by Arch Linux.
local signing_key = "108F66205EAEB0AAA8DD5E1C85AB96E6FA1BE5FE"
-- The LLVM sources Rust builds its profiler runtime from, as Arch Linux
-- does: the release @core/llvm is built from (same hash as there).
local llvm_version = "23.1.6"
local llvm_sha512 = "03beadbaf13ec29911d3934395cfa19a7d77d6c50532e70375f5c1d43369a9b17c10f00325c08d874776df6679a3bee77ce50110408748a3f661372f1fdfbce6"

metadata({
	name = "rust",
	repo = "core",
	version = version,
	revision = "1",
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
					"pacman:clang",
					"pacman:cmake",
					"pacman:compiler-rt",
					"pacman:curl",
					"pacman:gcc",
					"pacman:libffi",
					"pacman:libgit2",
					"pacman:libssh2",
					"pacman:lld",
					"pacman:llvm",
					"pacman:ninja",
					"pacman:openssl",
					"pacman:patch",
					"pacman:perl",
					"pacman:python",
					-- Rust is built with Rust (the stage0 compiler).
					"pacman:rust",
					"pacman:sqlite",
					"pacman:zlib",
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
	env = { VER = version, SHA512 = sha512, LLVM_VER = llvm_version, LLVM_SHA512 = llvm_sha512 },
}

function prepare()
	-- prepare() runs again for every sub-package in the same build
	-- directory; download, verify and unpack only once.
	if UTILS.FS.exists(BUILD_DIR .. "/.zoi-prepared") then
		return
	end
	local tarball = "rustc-" .. version .. "-src.tar.xz"
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors "https://static.rust-lang.org/dist/rustc-$VER-src.tar.xz" -o "rustc-$VER-src.tar.xz"
		curl -sSfL --retry 3 --retry-all-errors "https://static.rust-lang.org/dist/rustc-$VER-src.tar.xz.asc" -o "rustc-$VER-src.tar.xz.asc"
		echo "$SHA512  rustc-$VER-src.tar.xz" | sha512sum -c -
		curl -sSfL --retry 3 --retry-all-errors \
			"https://github.com/llvm/llvm-project/releases/download/llvmorg-$LLVM_VER/llvm-project-$LLVM_VER.src.tar.xz" \
			-o "llvm-project-$LLVM_VER.src.tar.xz"
		echo "$LLVM_SHA512  llvm-project-$LLVM_VER.src.tar.xz" | sha512sum -c -
	]],
		opts
	)
	local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. signing_key .. ".asc"
	if not verifySignature(tarball, tarball .. ".asc", key) then
		error("bad upstream signature on " .. tarball)
	end
	-- Arch Linux's patches (system stage0, LLVM targets, lld, linkers and
	-- library directories), the LLVM sources in place of the bundled
	-- submodule, and the build configuration.
	cmd(
		[[
		tar -xf "rustc-$VER-src.tar.xz"
		tar -xf "llvm-project-$LLVM_VER.src.tar.xz"
		cd "rustc-$VER-src"
		for p in "$PKGLUADIR"/patches/*.patch; do
			patch -Np1 -i "$p"
		done
		rm -rf src/llvm-project
		ln -sr "../llvm-project-$LLVM_VER.src" src/llvm-project
		clangdir="$(clang -print-resource-dir)"
		sed -e "s|%description%|Parlex Linux rust $VER|g" \
			-e "s|%clangdir%|$clangdir|g" \
			"$PKGLUADIR/files/bootstrap.toml" > bootstrap.toml
		touch "$BUILD_DIR/.zoi-prepared"
	]],
		opts
	)
end

function build()
	-- build() runs again for every sub-package; the first run builds all.
	if UTILS.FS.exists(BUILD_DIR .. "/.zoi-built") then
		return
	end
	-- As Arch Linux, except that Arch first builds an instrumented compiler
	-- to optimize rustc with profile data (PGO), which more than doubles
	-- the build time.
	cmd(
		[[
		cd "rustc-$VER-src"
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
		touch "$BUILD_DIR/.zoi-built"
	]],
		opts
	)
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
	local src = "rustc-" .. version .. "-src"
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
	cmd(
		[[
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/rustc" --version | grep -F "rustc $VER"
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/cargo" --version | grep -F "cargo"
	]],
		opts
	)
	return true
end

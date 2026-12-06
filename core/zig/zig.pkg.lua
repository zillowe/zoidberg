local version = ZOI.VERSION or "0.17.1"
-- The hash matches Gentoo's Manifest and Alpine Linux's APKBUILD (Zig signs
-- releases with minisign, which Zoi does not verify).
local sha512 = "f57a59c86ace6bf14698ba3c8c314cfb8716c0ce5ee6817f4c8f89fea90665a45df3f12fa6cc1fb04d49a4c503f76fe6bedf44b15a51f9110ecd667d9e7183fc"

metadata({
	name = "zig",
	repo = "core",
	version = version,
	revision = "1",
	description = "A general-purpose programming language and toolchain for maintaining robust, optimal, and reusable software",
	website = "https://ziglang.org/",
	git = "https://codeberg.org/ziglang/zig",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Zig Software Foundation",
		website = "https://ziglang.org/",
	},
	bins = { "zig" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	ci = {
		tags = {
			["linux-amd64"] = "saas-linux-large-amd64",
			linux = "saas-linux-large-amd64",
		},
	},
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "zig" },
		hints = { dnf = "zig", pacman = "zig" },
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/llvm22:clang",
					"zoi:@core/cmake",
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/llvm22:lld",
					"zoi:@core/llvm22",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/llvm22:clang",
			"zoi:@core/llvm22:libs",
			"zoi:@core/llvm22:lld",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://ziglang.org/download/$VER/zig-$VER.tar.xz" -o "zig-$VER.tar.xz"
		echo "$SHA512  zig-$VER.tar.xz" | sha512sum -c -
		tar -xf "zig-$VER.tar.xz"
	]],
		opts
	)
end

function build()
	-- As Arch Linux: against the shared LLVM 22 libraries, for a baseline
	-- x86-64 CPU and a glibc/kernel floor.
	cmd(
		[[
		cd "zig-$VER"
		cmake -B build \
			-DCMAKE_INSTALL_PREFIX=/usr \
			-DCMAKE_BUILD_TYPE=None \
			-DCMAKE_PREFIX_PATH=/usr/lib/llvm22 \
			-DZIG_PIE=ON \
			-DZIG_SHARED_LLVM=ON \
			-DZIG_USE_LLVM_CONFIG=ON \
			-DZIG_TARGET_TRIPLE=native-linux.6.12-gnu.2.40 \
			-DZIG_TARGET_MCPU=baseline \
			.
		cmake --build build
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "zig-$VER"
		DESTDIR="$ROOT" cmake --install build
		mkdir -p "$ROOT/usr/share/doc"
		mv "$ROOT/usr/doc" "$ROOT/usr/share/doc/zig"
	]],
		opts
	)
	zlicense("zig-" .. version .. "/LICENSE")
end

function test()
	cmd([["$ROOT/usr/bin/zig" version | grep -Fx "$VER"]], opts)
	return true
end

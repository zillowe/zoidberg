local version = ZOI.VERSION or "0.17.1"
-- The hash matches Gentoo's Manifest and Alpine Linux's APKBUILD. The
-- release is also checked against its Minisign signature, with the key
-- published on https://ziglang.org/download/.
local sha512 = "f57a59c86ace6bf14698ba3c8c314cfb8716c0ce5ee6817f4c8f89fea90665a45df3f12fa6cc1fb04d49a4c503f76fe6bedf44b15a51f9110ecd667d9e7183fc"

metadata({
	name = "zig",
	repo = "core",
	version = version,
	revision = "3",
	-- No link-time optimisation, as Arch Linux (options=(!lto)).
	build_flags = {
		cflags = { remove = { "-flto=auto", "-ffat-lto-objects" } },
		ldflags = { remove = { "-flto=auto" } },
	},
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
	sources = {
		{
			url = "https://ziglang.org/download/" .. version .. "/zig-" .. version .. ".tar.xz",
			sha512 = sha512,
			sig = ".minisig",
			keys = { "minisign:RWSGOq2NVecA2UPNdBUZykf1CCb147pkmdtYxgb3Ti+JO/wCYvhbAb/U" },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/llvm22:clang",
					"zoi:@core/cmake",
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
local opts = { check = true, env = { VER = version } }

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
	-- The staged zig, with its staged standard library and caches of its
	-- own: a Zig program built and run (its exit status), and a C program
	-- compiled by zig cc and run.
	cmd(
		[[
		Z="$ROOT/usr/bin/zig"
		"$Z" version | grep -qFx "$VER"
		w="$(mktemp -d "$PWD/zig-test.XXXXXX")"
		export ZIG_GLOBAL_CACHE_DIR="$w/gcache" ZIG_LOCAL_CACHE_DIR="$w/lcache"
		printf 'pub fn main() u8 {\n    return 42;\n}\n' > "$w/t.zig"
		"$Z" build-exe "$w/t.zig" -femit-bin="$w/t"
		set +e
		"$w/t"
		rc=$?
		set -e
		test "$rc" = 42
		printf '#include <stdio.h>\nint main(void) { puts("zoi"); return 0; }\n' > "$w/c.c"
		"$Z" cc "$w/c.c" -o "$w/c"
		test "$("$w/c")" = zoi
		rm -rf "$w"
	]],
		opts
	)
	return true
end

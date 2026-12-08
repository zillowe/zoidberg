-- bpftool and the other BPF tools from the kernel sources (Arch Linux's
-- bpf, from linux-tools). The same release and source checks as
-- @core/linux, without its Parlex patchset.
local version = ZOI.VERSION or "7.3.8"
local base_ver = string.match(version, "^(%d+%.%d+)") or "7.3"
-- linux-<base>.tar.xz and patch-<version>.xz, as @core/linux pins them.
local base_sha512 =
	"14b99ea7cc2adc0798a183ac5f3e184587f2496c3b2d1d53b625574389891c69e8be375b5d03875fe859b09ac9314aa15da604087274ba815671135bd6a0e590"
local patch_sha512 =
	"c0f77e62fbc83d6e68231b20d13c5a75eecb0f951107a96e0787ef7dc676843c0e8f2f3e7b580be1d5569ce0a9e3a36c5c5dcdf5435dd39bd88719222e5834a3"
-- Greg Kroah-Hartman signs the kernel.org tarballs.
local signing_key = "647F28654894E3BD457199BE38DBBDC86092693E"

metadata({
	name = "bpf",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "BPF tools",
	website = "https://kernel.org",
	git = "https://git.kernel.org/pub/scm/linux/kernel/git/stable/linux.git",
	license = "GPL-2.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Linux kernel developers",
		website = "https://kernel.org",
	},
	bins = { "bpf_asm", "bpf_dbg", "bpf_jit_disasm", "bpftool" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "bpftool" },
		hints = { dnf = "bpftool", pacman = "bpf" },
	},
	tags = { "c", "cli", "bpf", "kernel" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/binutils",
					"zoi:@core/bison",
					"zoi:@core/llvm:clang",
					"zoi:@core/curl",
					"zoi:@core/flex",
					"zoi:@core/gcc",
					"zoi:@core/libcap",
					"zoi:@core/elfutils:libelf",
					"zoi:@core/llvm",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/python/docutils",
					"zoi:@core/readline",
					"zoi:@core/xz",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/binutils",
			"zoi:@core/elfutils:libelf",
			"zoi:@core/glibc",
			"zoi:@core/libcap",
			"zoi:@core/llvm:libs",
			"zoi:@core/readline",
			"zoi:@core/zlib",
			"zoi:@core/zstd",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = {
	check = true,
	env = { VER = version, BASE = base_ver, BASE_SHA512 = base_sha512, PATCH_SHA512 = patch_sha512 },
}

function prepare()
	cmd(
		[[
		fetch() {
			for base in \
				"https://cdn.kernel.org/pub/linux/kernel/v${BASE%%.*}.x" \
				"https://mirrors.edge.kernel.org/pub/linux/kernel/v${BASE%%.*}.x" \
				"https://www.kernel.org/pub/linux/kernel/v${BASE%%.*}.x"; do
				curl -sSfL --retry 3 --retry-all-errors "$base/$1" -o "$1" && return 0
			done
			return 1
		}
		fetch "linux-$BASE.tar.xz"
		fetch "linux-$BASE.tar.sign"
		echo "$BASE_SHA512  linux-$BASE.tar.xz" | sha512sum -c -
		if [ "$VER" != "$BASE" ]; then
			fetch "patch-$VER.xz"
			echo "$PATCH_SHA512  patch-$VER.xz" | sha512sum -c -
		fi
		# kernel.org signs the uncompressed tar.
		xz -dk "linux-$BASE.tar.xz"
	]],
		opts
	)
	local tar = "linux-" .. base_ver .. ".tar"
	local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. signing_key .. ".asc"
	if not verifySignature(tar, tar .. ".sign", key) then
		error("bad upstream signature on " .. tar .. ".xz")
	end
	cmd(
		[[
		tar -xf "linux-$BASE.tar"
		rm -f "linux-$BASE.tar"
		if [ "$VER" != "$BASE" ]; then
			mv "linux-$BASE" "linux-$VER"
			xz -dc "patch-$VER.xz" | patch -d "linux-$VER" -Np1 -s
		fi
	]],
		opts
	)
end

function build()
	-- As Arch Linux: bpftool (and its man pages) first in its own
	-- directory, then the other tools, without runqslower (which needs a
	-- kernel image).
	cmd(
		[[
		cd "linux-$VER/tools/bpf"
		make -j1 -C bpftool all doc
		make -W runqslower
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "linux-$VER/tools/bpf"
		make -W runqslower_install install prefix=/usr DESTDIR="$ROOT"
		mv "$ROOT/usr/sbin/bpftool" "$ROOT/usr/bin/bpftool"
		rmdir "$ROOT/usr/sbin"
		make -C bpftool doc-install prefix=/usr/share DESTDIR="$ROOT"
	]],
		opts
	)
	zlicense("linux-" .. version .. "/COPYING")
	zlicense("linux-" .. version .. "/LICENSES/preferred/GPL-2.0")
end

function test()
	cmd([["$ROOT/usr/bin/bpftool" version]], opts)
	return true
end

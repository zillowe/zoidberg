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

-- kernel.org's mirrors of the v<major>.x directory.
local kernel_dir = "/pub/linux/kernel/v" .. string.match(base_ver, "^%d+") .. ".x/"
local function kernel_org(file)
	return {
		"https://cdn.kernel.org" .. kernel_dir .. file,
		"https://mirrors.edge.kernel.org" .. kernel_dir .. file,
		"https://www.kernel.org" .. kernel_dir .. file,
	}
end
local kernel_sources = {
	{
		url = kernel_org("linux-" .. base_ver .. ".tar.xz"),
		sha512 = base_sha512,
		-- kernel.org signs the uncompressed tar.
		sig = kernel_org("linux-" .. base_ver .. ".tar.sign"),
		sig_decompressed = true,
		keys = { signing_key },
	},
}
-- The stable patch from <base> to <upstream>, unless they are the same.
if version ~= base_ver then
	table.insert(kernel_sources, {
		url = kernel_org("patch-" .. version .. ".xz"),
		sha512 = patch_sha512,
	})
end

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
	sources = kernel_sources,
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/binutils",
					"zoi:@core/bison",
					"zoi:@core/llvm:clang",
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
	env = { VER = version, BASE = base_ver },
}

function prepare()
	cmd(
		[[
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

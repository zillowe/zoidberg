local version = ZOI.VERSION or "7.3"
-- The kernel.org tarball, as Arch Linux uses it; the same file and hash as
-- the base tarball core/linux builds from.
local sha512 =
	"14b99ea7cc2adc0798a183ac5f3e184587f2496c3b2d1d53b625574389891c69e8be375b5d03875fe859b09ac9314aa15da604087274ba815671135bd6a0e590"
-- Greg Kroah-Hartman signs the kernel.org tarballs (one of the keys Arch
-- Linux lists).
local signing_key = "647F28654894E3BD457199BE38DBBDC86092693E"

metadata({
	name = "api-headers",
	repo = "core/linux",
	version = version,
	revision = "1",
	description = "Kernel headers sanitized for use in userspace",
	website = "https://www.kernel.org",
	-- The userspace API headers carry the syscall exception (Arch Linux
	-- lists GPL-2.0-only).
	license = "GPL-2.0-only WITH Linux-syscall-note",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Linus Torvalds and Linux Kernel Contributors",
		website = "https://kernel.org",
	},
	replaces = { "@core/linux-api-headers<=7.3" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "c", "headers", "kernel", "linux" },
	sources = {
		{
			url = {
				"https://cdn.kernel.org/pub/linux/kernel/v" .. (version:gsub("%..*$", "")) .. ".x/linux-" .. version .. ".tar.xz",
				"https://mirrors.edge.kernel.org/pub/linux/kernel/v" .. (version:gsub("%..*$", "")) .. ".x/linux-" .. version .. ".tar.xz",
				"https://www.kernel.org/pub/linux/kernel/v" .. (version:gsub("%..*$", "")) .. ".x/linux-" .. version .. ".tar.xz",
			},
			sha512 = sha512,
			sig = {
				"https://cdn.kernel.org/pub/linux/kernel/v" .. (version:gsub("%..*$", "")) .. ".x/linux-" .. version .. ".tar.sign",
				"https://mirrors.edge.kernel.org/pub/linux/kernel/v" .. (version:gsub("%..*$", "")) .. ".x/linux-" .. version .. ".tar.sign",
				"https://www.kernel.org/pub/linux/kernel/v" .. (version:gsub("%..*$", "")) .. ".x/linux-" .. version .. ".tar.sign",
			},
			sig_decompressed = true,
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/rsync",
					"zoi:@core/xz",
				},
			},
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function build()
	-- As Arch Linux: a clean tree, then headers_install in package().
	cmd([[make -C "linux-$VER" mrproper]], opts)
end

function package()
	cmd([[make -C "linux-$VER" INSTALL_HDR_PATH="$ROOT/usr" headers_install]], opts)

	local src = "linux-" .. version
	zlicense(src .. "/COPYING")
	zlicense(src .. "/LICENSES/preferred/GPL-2.0")
	zlicense(src .. "/LICENSES/exceptions/Linux-syscall-note")
end

function test()
	-- The staged headers: the version they describe, and a program that
	-- includes a spread of them (netlink, io_uring, BPF, input, file
	-- systems) compiling with them ahead of the build machine's.
	cmd(
		[[
		I="$ROOT/usr/include"
		major="${VER%%.*}"
		minor="${VER#*.}"
		minor="${minor%%.*}"
		w="$(mktemp -d "$PWD/lah-test.XXXXXX")"
		cat > "$w/t.c" <<'C'
#include <stdio.h>
#include <linux/version.h>
#include <linux/netlink.h>
#include <linux/rtnetlink.h>
#include <linux/io_uring.h>
#include <linux/bpf.h>
#include <linux/input.h>
#include <linux/fs.h>
#include <asm/unistd.h>
int main(void)
{
	printf("%d.%d\n", LINUX_VERSION_CODE >> 16, (LINUX_VERSION_CODE >> 8) & 0xff);
	return __NR_read == 0 && NETLINK_ROUTE == 0 && BPF_PROG_LOAD > 0 ? 0 : 1;
}
C
		gcc -I"$I" "$w/t.c" -o "$w/t"
		test "$("$w/t")" = "$major.$minor"
		rm -rf "$w"
	]],
		opts
	)
	return true
end

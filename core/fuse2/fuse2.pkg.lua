local version = ZOI.VERSION or "2.9.9"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
-- The hash matches Arch Linux's sha512sums.
local sha512 =
	"3d82fafd04f2924299bb09d2bb144935fa004a43fb9a6568e2e1cc5a60fded2efa1711029a0d7f12b3e6e4501f7217f2ee3545646d89da8dece083cb390f23e2"
-- Release signing key (Nikolaus Rath), the one Arch Linux lists. It expired
-- in 2024; the 2019 signature was made while it was valid, and the build
-- verifies it (zoi package doctor warns that the key is not valid today).
local signing_key = "ED31791B2C5C1613AF388B8AD113FCAC3C4E599F"

-- The legacy libfuse 2 (libfuse.so.2), which AppImages and older FUSE
-- filesystems still need. It installs side by side with fuse3.
-- As Arch Linux builds it, with its two patches (patches/, matching its
-- sha512sums). Upstream's tests need /dev/fuse and are not run (Arch runs
-- none either).
metadata({
	name = "fuse2",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Interface for userspace programs to export a filesystem to the Linux kernel",
	website = "https://github.com/libfuse/libfuse",
	git = "https://github.com/libfuse/libfuse",
	license = "GPL-2.0-only AND LGPL-2.1-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Miklos Szeredi, Nikolaus Rath and the libfuse contributors",
		website = "https://github.com/libfuse/libfuse",
	},
	bins = { "fusermount", "mount.fuse", "ulockmgr_server" },
	provides = { "libfuse.so", "libulockmgr.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libfuse.so.2", "libulockmgr.so.1" },
		hints = { dnf = "fuse-libs", pacman = "fuse2" },
	},
	tags = { "c", "library", "filesystem", "fuse" },
	sources = {
		{
			url = "https://github.com/libfuse/libfuse/releases/download/fuse-" .. version .. "/fuse-" .. version .. ".tar.gz",
			sha512 = sha512,
			sig = ".asc",
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- autoconf, automake, libtool and gettext for autoreconf
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/fuse3:common",
			"zoi:@core/glibc",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local src = "fuse-" .. version

function prepare()
	-- Arch Linux's patches: detect glibc 2.34's closefrom() and include
	-- <linux/types.h> in fuse_kernel.h. The first changes configure.ac.
	sh.run(
		[[
		cd "$SRC"
		patch -Np1 -i "$PKGLUADIR/patches/conditionally-define-closefrom.patch"
		patch -Np1 -i "$PKGLUADIR/patches/clean-includes.patch"
		autoreconf -fiv -I /usr/share/gettext/m4
	]],
		{ SRC = src }
	)
end

function build()
	-- Arch Linux's options: udev rules and mount.fuse in /usr.
	sh.run(
		[[
		cd "$SRC"
		UDEV_RULES_PATH=/usr/lib/udev/rules.d MOUNT_FUSE_PATH=/usr/bin \
			./configure --prefix=/usr --libdir=/usr/lib --enable-lib --enable-util --disable-example
	]],
		{ SRC = src }
	)
	autotools.make(src)
end

function package()
	-- make install makes fusermount setuid root (Zoi keeps the bit on
	-- system installs) and tries to create /dev/fuse.
	autotools.install(src)
	sh.run([[
		# As Arch Linux: no SysV init script, and udev handles /dev/fuse.
		rm -r "$ROOT/etc/init.d" "$ROOT/dev"
		chmod 4755 "$ROOT/usr/bin/fusermount"
		find "$ROOT/usr/lib" -name '*.la' -delete
	]])
	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.LIB")
end

function test()
	-- Mounting needs /dev/fuse: the staged tools, setuid fusermount, the
	-- udev rule, and a program built against the staged header reporting
	-- the API version.
	sh.run([[
		"$ROOT/usr/bin/fusermount" -V
		test -x "$ROOT/usr/bin/mount.fuse"
		test -u "$ROOT/usr/bin/fusermount"
		test -e "$ROOT/usr/lib/libulockmgr.so.1"
		test -e "$ROOT/usr/lib/udev/rules.d/99-fuse.rules"
		w="$(mktemp -d "$PWD/fuse2-test.XXXXXX")"
		cd "$w"
		cat > t.c <<'C'
#define FUSE_USE_VERSION 26
#include <stdio.h>
#include <fuse.h>
int main(void) { printf("%d\n", fuse_version()); return 0; }
C
		gcc -D_FILE_OFFSET_BITS=64 -I"$ROOT/usr/include/fuse" t.c -o t -L"$ROOT/usr/lib" -lfuse
		test "$(LD_LIBRARY_PATH="$ROOT/usr/lib" ./t)" = 29
		cd - >/dev/null
		rm -rf "$w"
	]])
	return true
end

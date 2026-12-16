local version = ZOI.VERSION or "2.9.9"
local sha512 = "3d82fafd04f2924299bb09d2bb144935fa004a43fb9a6568e2e1cc5a60fded2efa1711029a0d7f12b3e6e4501f7217f2ee3545646d89da8dece083cb390f23e2"
-- Release signing key (Nikolaus Rath), the one Arch Linux lists. It expired
-- in 2024; the 2019 signature was made while it was valid.
local signing_key = "ED31791B2C5C1613AF388B8AD113FCAC3C4E599F"

-- The legacy libfuse 2 (libfuse.so.2), which AppImages and older FUSE
-- filesystems still need. It installs side by side with fuse3.
metadata({
	name = "fuse2",
	repo = "core",
	version = version,
	revision = "1",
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
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- autoconf, automake, libtool and gettext for autoreconf
					"zoi:@core/curl",
					"zoi:@core/gcc",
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
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	local tarball = "fuse-" .. version .. ".tar.gz"
	cmd(
		[[
		base="https://github.com/libfuse/libfuse/releases/download/fuse-$VER"
		curl -sSfL --retry 3 --retry-all-errors "$base/fuse-$VER.tar.gz" -o "fuse-$VER.tar.gz"
		curl -sSfL --retry 3 --retry-all-errors "$base/fuse-$VER.tar.gz.asc" -o "fuse-$VER.tar.gz.asc"
		echo "$SHA512  fuse-$VER.tar.gz" | sha512sum -c -
	]],
		opts
	)
	local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. signing_key .. ".asc"
	if not verifySignature(tarball, tarball .. ".asc", key) then
		error("bad upstream signature on " .. tarball)
	end
	-- Arch Linux's patches: detect glibc 2.34's closefrom() and include
	-- <linux/types.h> in fuse_kernel.h.
	cmd(
		[[
		tar -xf "fuse-$VER.tar.gz"
		cd "fuse-$VER"
		patch -Np1 -i "$PKGLUADIR/patches/conditionally-define-closefrom.patch"
		patch -Np1 -i "$PKGLUADIR/patches/clean-includes.patch"
		autoreconf -fiv -I /usr/share/gettext/m4
	]],
		opts
	)
end

function build()
	-- Options follow Arch Linux's PKGBUILD.
	cmd(
		[[
		cd "fuse-$VER"
		UDEV_RULES_PATH=/usr/lib/udev/rules.d MOUNT_FUSE_PATH=/usr/bin \
			./configure \
				--prefix=/usr \
				--libdir=/usr/lib \
				--enable-lib \
				--enable-util \
				--disable-example
		make -j"$(nproc)"
	]],
		opts
	)
end

function package()
	-- make install makes fusermount setuid root (Zoi keeps the bit on
	-- system installs) and tries to create /dev/fuse.
	cmd(
		[[
		cd "fuse-$VER"
		make DESTDIR="$ROOT" install
		# As Arch Linux: no SysV init script, and udev handles /dev/fuse.
		rm -r "$ROOT/etc/init.d"
		rm -r "$ROOT/dev"
		chmod 4755 "$ROOT/usr/bin/fusermount"
	]],
		opts
	)

	zlicense("fuse-" .. version .. "/COPYING")
	zlicense("fuse-" .. version .. "/COPYING.LIB")
end

function test()
	cmd(
		[[
		"$ROOT/usr/bin/fusermount" -V
		test -x "$ROOT/usr/bin/mount.fuse"
		test -e "$ROOT/usr/lib/libfuse.so.2"
		test -e "$ROOT/usr/lib/libulockmgr.so.1"
		test -e "$ROOT/usr/lib/udev/rules.d/99-fuse.rules"
		test -u "$ROOT/usr/bin/fusermount"
	]],
		opts
	)
	return true
end

local version = ZOI.VERSION or "2.03.44"
local sha512 =
	"6dea4cb0d21fff65a8c84ac6cf00a1080547a19c88bab8b2203888c7fb9428447373e33f78566a7abdaf93778ee1d2459c74b545537f9c4a818bc128e4297013"
-- Upstream signs releases (key D501A478440AE2FD130A1BE8B9112431E509039F, Marian Csontos),
-- but every published copy of that key has expired, which Zoi's verifier
-- rejects. The signature was checked with gpg when this hash was recorded;
-- the pinned hash is the trust anchor.

metadata({
	name = "device-mapper",
	repo = "core",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "Device mapper userspace library and tools",
	website = "https://sourceware.org/dm/",
	license = "GPL-2.0-only AND LGPL-2.1-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Red Hat",
		website = "https://sourceware.org/lvm2/",
	},
	bins = { "dmsetup", "dmstats", "dmeventd", "blkdeactivate" },
	provides = { "libdevmapper.so", "libdevmapper-event.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libdevmapper-event.so.1.02", "libdevmapper.so.1.02" },
		hints = { dnf = "device-mapper-event-libs device-mapper-libs", pacman = "device-mapper" },
	},
	tags = { "c", "library", "cli", "storage" },
})

dependencies({
	build = {
		types = {
			source = {
				-- The whole of LVM2 is built, as Arch Linux builds
				-- device-mapper and lvm2 from one configured tree.
				required = {
					"zoi:@core/bash",
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/libaio",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/readline",
					"zoi:@core/systemd",
					"zoi:@core/thin-provisioning-tools",
					"zoi:@core/util-linux",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glibc",
			"zoi:@core/systemd:libs",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
-- The build system requires bash
-- (https://www.redhat.com/archives/linux-lvm/2020-January/msg00004.html).
local opts = { check = true, env = { VER = version, SHA512 = sha512, CONFIG_SHELL = "/bin/bash" } }

function prepare()
	local tarball = "LVM2." .. version .. ".tgz"
	cmd(
		[[
		fetch() {
			for base in \
				"https://sourceware.org/pub/lvm2" \
				"https://mirrors.kernel.org/sourceware/lvm2"; do
				curl -sSfL --retry 3 --retry-all-errors "$base/$1" -o "$1" && return 0
			done
			return 1
		}
		fetch "LVM2.$VER.tgz"
		echo "$SHA512  LVM2.$VER.tgz" | sha512sum -c -
	]],
		opts
	)
	-- As Arch Linux: drop the [Install] section of the units that are
	-- enabled by default (through the links package() creates here and in
	-- core/lvm2).
	cmd(
		[[
		tar -xf "LVM2.$VER.tgz"
		cd "LVM2.$VER"
		sed -i -e '/^\[Install\]$/,$d' \
			scripts/dm_event_systemd_red_hat.socket.in \
			scripts/lvm2_lvmpolld_systemd_red_hat.socket.in \
			scripts/lvm2_monitoring_systemd_red_hat.service.in
	]],
		opts
	)
end

function build()
	-- Options follow Arch Linux's PKGBUILD (the same as core/lvm2's, which
	-- builds this tree for the LVM half).
	cmd(
		[[
		cd "LVM2.$VER"
		./configure \
			CONFIG_SHELL=/bin/bash \
			--prefix=/usr \
			--sbindir=/usr/bin \
			--sysconfdir=/etc \
			--localstatedir=/var \
			--enable-cmdlib \
			--enable-dmeventd \
			--enable-lvmpolld \
			--enable-pkgconfig \
			--enable-readline \
			--enable-udev_rules \
			--enable-udev_sync \
			--enable-write_install \
			--with-cache=internal \
			--with-default-dm-run-dir=/run \
			--with-default-locking-dir=/run/lock/lvm \
			--with-default-pid-dir=/run \
			--with-default-run-dir=/run/lvm \
			--with-libexecdir=/usr/lib/lvm2 \
			--with-systemdsystemunitdir=/usr/lib/systemd/system \
			--with-thin=internal \
			--with-udev-prefix=/usr
		make -j"$(nproc)"
	]],
		opts
	)
end

function package()
	-- What Arch Linux's package_device-mapper installs: libdevmapper,
	-- dmsetup, dmstats, dmeventd and libdevmapper-event, blkdeactivate, the
	-- device-mapper udev rules and man pages, and the dm-event units
	-- (socket enabled). The other units belong to core/lvm2.
	cmd(
		[[
		cd "LVM2.$VER"
		make DESTDIR="$ROOT" install_device-mapper

		units="$ROOT/usr/lib/systemd/system"
		make DESTDIR="$ROOT" install_systemd_units
		rm -f "$units/blk-availability.service" "$units"/lvm*
		install -d -m0755 "$units/sockets.target.wants"
		ln -sf ../dm-event.socket "$units/sockets.target.wants/dm-event.socket"
	]],
		opts
	)

	local src = "LVM2." .. version
	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.LIB")
end

function test()
	-- dmsetup asks the kernel's device mapper for its version, which a build
	-- sandbox may not have; check the staged files instead.
	cmd(
		[[
		test -x "$ROOT/usr/bin/dmsetup"
		test -x "$ROOT/usr/bin/dmeventd"
		test -f "$ROOT/usr/include/libdevmapper-event.h"
		test -e "$ROOT/usr/lib/libdevmapper-event.so"
		test -f "$ROOT/usr/lib/systemd/system/dm-event.socket"
	]],
		opts
	)
	return true
end

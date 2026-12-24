local version = ZOI.VERSION or "2.03.44"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
local sha512 =
	"6dea4cb0d21fff65a8c84ac6cf00a1080547a19c88bab8b2203888c7fb9428447373e33f78566a7abdaf93778ee1d2459c74b545537f9c4a818bc128e4297013"
-- Upstream signs releases (Marian Csontos). Arch Linux's copy of the key
-- expired in 2022; keys.openpgp.org has it refreshed (valid until 2029),
-- and that is the copy in keys/pgp.
local signing_key = "D501A478440AE2FD130A1BE8B9112431E509039F"

metadata({
	name = "lvm2",
	repo = "core",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "Logical Volume Manager 2 utilities",
	website = "https://sourceware.org/lvm2/",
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
	-- main:          the LVM tools and liblvm2cmd
	-- device-mapper: libdevmapper, dmsetup and dmeventd, which other
	--                storage tools use without LVM
	sub_packages = { "main", "device-mapper" },
	main_subs = { "main" },
	sub_bins = {
		main = {
			"lvm",
			"lvmconfig",
			"lvmdevices",
			"lvmdump",
			"lvmpolld",
			"lvcreate",
			"lvdisplay",
			"lvextend",
			"lvremove",
			"lvresize",
			"lvs",
			"pvcreate",
			"pvdisplay",
			"pvs",
			"vgcreate",
			"vgchange",
			"vgdisplay",
			"vgs",
			"fsadm",
		},
		["device-mapper"] = { "dmsetup", "dmstats", "dmeventd", "blkdeactivate" },
	},
	sub_provides = {
		main = {},
		["device-mapper"] = { "libdevmapper.so", "libdevmapper-event.so" },
	},
	-- core/device-mapper was a package of its own.
	-- Zoi before 1.35.5 only knows `replaces`, and moves it to the whole
	-- package.
	replaces = { "@core/device-mapper<=2.03.44" },
	sub_replaces = {
		["device-mapper"] = { "@core/device-mapper<=2.03.44" },
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libdevmapper-event-lvm2.so.2.03", "liblvm2cmd.so.2.03" },
			hints = { dnf = "lvm2-libs", pacman = "lvm2" },
		},
		["device-mapper"] = {
			libs = { "libdevmapper-event.so.1.02", "libdevmapper.so.1.02" },
			hints = { dnf = "device-mapper-event-libs device-mapper-libs", pacman = "device-mapper" },
		},
	},
	sub_backup = {
		main = {
			"${usrroot}/etc/lvm/lvm.conf",
			"${usrroot}/etc/lvm/lvmlocal.conf",
		},
		["device-mapper"] = {},
	},
	tags = { "c", "cli", "storage", "lvm" },
	sources = {
		{
			url = {
				"https://sourceware.org/pub/lvm2/LVM2." .. version .. ".tgz",
				"https://mirrors.kernel.org/sourceware/lvm2/LVM2." .. version .. ".tgz",
			},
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
					"zoi:@core/bash",
					"zoi:@core/gcc",
					"zoi:@core/libaio",
					"zoi:@core/libselinux",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/readline",
					"zoi:@core/systemd",
					-- configure records the paths of thin_check and
					-- cache_check found on the build host.
					"zoi:@core/thin-provisioning-tools",
					"zoi:@core/util-linux",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/glibc",
			"zoi:@core/libselinux",
			"zoi:@core/systemd:libs",
		},
		sub_packages = {
			main = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/glibc",
					"zoi:@core/libaio",
					"zoi:@core/lvm2:device-mapper",
					"zoi:@core/readline",
					"zoi:@core/systemd:libs",
					"zoi:@core/thin-provisioning-tools",
					"zoi:@core/util-linux:libs",
				},
			},
			["device-mapper"] = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glibc",
					"zoi:@core/systemd:libs",
				},
			},
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
-- The build system requires bash
-- (https://www.redhat.com/archives/linux-lvm/2020-January/msg00004.html).
local opts = { check = true, env = { VER = version, CONFIG_SHELL = "/bin/bash" } }

local src = "LVM2." .. version

function prepare()
	-- The release tarball (Arch Linux builds the signed git tag; the
	-- tarball is the same release with its generated files included).
	once.run("prepared", function()
		sh.run(
			[[
			# As Arch Linux: drop the [Install] section of the units that
			# are enabled by default (through the links package() creates).
			cd "$SRC"
			sed -i -e '/^\[Install\]$/,$d' \
				scripts/dm_event_systemd_red_hat.socket.in \
				scripts/lvm2_lvmpolld_systemd_red_hat.socket.in \
				scripts/lvm2_monitoring_systemd_red_hat.service.in
		]],
			{ SRC = src }
		)
	end)
end

function build()
	-- Options follow Arch Linux's PKGBUILD.
	once.run("built", function()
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
				--enable-selinux \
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
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	if sub == "device-mapper" then
		-- What Arch Linux's package_device-mapper installs: libdevmapper,
		-- dmsetup, dmstats, dmeventd and libdevmapper-event, blkdeactivate, the
		-- device-mapper udev rules and man pages, and the dm-event units
		-- (socket enabled). The other units belong to main.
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
	else
		-- What Arch Linux's package_lvm2 installs: the LVM tools, liblvm2cmd,
		-- the dmeventd plugins, /etc/lvm, udev rules, systemd units and the
		-- generator. libdevmapper, dmsetup, dmeventd, libdevmapper-event, the
		-- device-mapper udev rules and the dm-event units are in the
		-- device-mapper sub-package.
		cmd(
			[[
			cd "LVM2.$VER"
			make -j1 DESTDIR="$ROOT" install_lvm2
			install -d "$ROOT/etc/lvm/archive" "$ROOT/etc/lvm/backup"

			units="$ROOT/usr/lib/systemd/system"
			make DESTDIR="$ROOT" install_systemd_units
			rm -f "$units"/dm-*
			install -d -m0755 "$units/sysinit.target.wants"
			ln -sf ../lvm2-lvmpolld.socket "$units/sysinit.target.wants/lvm2-lvmpolld.socket"
			ln -sf ../lvm2-monitor.service "$units/sysinit.target.wants/lvm2-monitor.service"
			make DESTDIR="$ROOT" install_systemd_generators
		]],
			opts
		)
	end

	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.LIB")
end

function test(args)
	-- Nothing here needs the kernel's device mapper or a block device,
	-- which a build sandbox may not have.
	if args and args.sub == "device-mapper" then
		-- The staged files, and a program built against the staged
		-- libdevmapper that reports the library's version.
		cmd(
			[[
			test -x "$ROOT/usr/bin/dmsetup"
			test -x "$ROOT/usr/bin/dmeventd"
			test -f "$ROOT/usr/include/libdevmapper-event.h"
			test -e "$ROOT/usr/lib/libdevmapper-event.so"
			test -f "$ROOT/usr/lib/systemd/system/dm-event.socket"
			test -L "$ROOT/usr/lib/systemd/system/sockets.target.wants/dm-event.socket"
			test -f "$ROOT/usr/lib/udev/rules.d/10-dm.rules"
			w="$(mktemp -d "$PWD/dm-test.XXXXXX")"
			cat > "$w/t.c" <<'C'
#include <stdio.h>
#include <string.h>
#include <libdevmapper.h>
int main(void)
{
	char v[64];
	if (!dm_get_library_version(v, sizeof(v)))
		return 1;
	puts(v);
	return strncmp(v, "1.02.", 5) ? 2 : 0;
}
C
			gcc -I"$ROOT/usr/include" "$w/t.c" -o "$w/t" -L"$ROOT/usr/lib" -ldevmapper
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$w/t"
			rm -rf "$w"
		]],
			opts
		)
		return true
	end
	-- The staged lvm with the staged liblvm2cmd and lvm.conf (not ones the
	-- build host may have installed): the shipped configuration validates,
	-- the default one prints, and the internal thin and cache segment types
	-- are built in. These commands process no metadata and touch no
	-- devices.
	cmd(
		[[
		export LD_LIBRARY_PATH="$ROOT/usr/lib" LVM_SYSTEM_DIR="$ROOT/etc/lvm"
		L="$ROOT/usr/bin/lvm"
		"$L" lvmconfig --validate
		"$L" lvmconfig --typeconfig default >/dev/null
		"$L" segtypes > lvm-segtypes.txt
		grep -qw thin lvm-segtypes.txt
		grep -qw cache lvm-segtypes.txt
		rm lvm-segtypes.txt
		test -L "$ROOT/usr/lib/systemd/system/sysinit.target.wants/lvm2-monitor.service"
		test -d "$ROOT/etc/lvm/backup"
	]],
		opts
	)
	return true
end

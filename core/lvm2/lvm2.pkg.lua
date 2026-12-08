local version = ZOI.VERSION or "2.03.44"
-- The same release tarball (and hash) core/device-mapper builds from.
local sha512 =
	"6dea4cb0d21fff65a8c84ac6cf00a1080547a19c88bab8b2203888c7fb9428447373e33f78566a7abdaf93778ee1d2459c74b545537f9c4a818bc128e4297013"
-- Upstream signs releases (key D501A478440AE2FD130A1BE8B9112431E509039F, Marian Csontos),
-- but every published copy of that key has expired, which Zoi's verifier
-- rejects. The signature was checked with gpg when this hash was recorded
-- for core/device-mapper; the pinned hash is the trust anchor.

metadata({
	name = "lvm2",
	repo = "core",
	version = version,
	revision = "1",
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
	bins = {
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
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libdevmapper-event-lvm2.so.2.03", "liblvm2cmd.so.2.03" },
		hints = { dnf = "lvm2-libs", pacman = "lvm2" },
	},
	backup = {
		"${usrroot}/etc/lvm/lvm.conf",
		"${usrroot}/etc/lvm/lvmlocal.conf",
	},
	tags = { "c", "cli", "storage", "lvm" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/libaio",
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
			"zoi:@core/device-mapper",
			"zoi:@core/glibc",
			"zoi:@core/libaio",
			"zoi:@core/readline",
			"zoi:@core/systemd:libs",
			"zoi:@core/thin-provisioning-tools",
			"zoi:@core/util-linux:libs",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
-- The build system requires bash
-- (https://www.redhat.com/archives/linux-lvm/2020-January/msg00004.html).
local opts = { check = true, env = { VER = version, SHA512 = sha512, CONFIG_SHELL = "/bin/bash" } }

function prepare()
	-- The release tarball (Arch Linux builds the signed git tag; the
	-- tarball is the same release with its generated files included).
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
		tar -xf "LVM2.$VER.tgz"

		# As Arch Linux: drop the [Install] section of the units that are
		# enabled by default (through the links package() creates).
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
	-- Options follow Arch Linux's PKGBUILD.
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
	-- What Arch Linux's package_lvm2 installs: the LVM tools, liblvm2cmd,
	-- the dmeventd plugins, /etc/lvm, udev rules, systemd units and the
	-- generator. libdevmapper, dmsetup, dmeventd, libdevmapper-event, the
	-- device-mapper udev rules and the dm-event units come from
	-- core/device-mapper, built from the same tree with the same options.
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

	local src = "LVM2." .. version
	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.LIB")
end

function test()
	-- The staged liblvm2cmd and lvm.conf, not ones the build host may have
	-- installed; printing the default configuration touches no devices.
	cmd(
		[[
		LD_LIBRARY_PATH="$ROOT/usr/lib" LVM_SYSTEM_DIR="$ROOT/etc/lvm" \
			"$ROOT/usr/bin/lvm" lvmconfig --typeconfig default >/dev/null
	]],
		opts
	)
	return true
end

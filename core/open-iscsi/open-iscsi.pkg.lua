local version = ZOI.VERSION or "2.1.13"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the tag; upstream publishes no release tarball,
-- checksum or signature, so the hash is of the archive as downloaded.
local sha256 = "1c3a8ad7d86e57d247a08c013f5055ef695b3a07ed760d1aea7d90b9f9011602"

-- Uses disks of other computers over the network (iSCSI): the daemon
-- iscsid, iscsiadm to find targets and log in, iscsiuio for network cards
-- that do iSCSI themselves, and libopeniscsiusr. ZoiOS's installer attaches
-- network disks with it. As Arch Linux builds it, with systemd and iSNS.

metadata({
	name = "open-iscsi",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "iSCSI initiator, to use disks over the network",
	website = "https://www.open-iscsi.com/",
	git = "https://github.com/open-iscsi/open-iscsi",
	-- The programs; libopeniscsiusr; iscsiuio's uIP network stack.
	license = "GPL-2.0-or-later AND LGPL-3.0-or-later AND BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Mike Christie, Lee Duncan, Chris Leech and the open-iscsi contributors",
		website = "https://github.com/open-iscsi/open-iscsi",
	},
	bins = {
		"brcm_iscsiuio",
		"iscsi-gen-initiatorname",
		"iscsi-iname",
		"iscsi_discovery",
		"iscsi_fw_login",
		"iscsi_offload",
		"iscsiadm",
		"iscsid",
		"iscsistart",
		"iscsiuio",
	},
	provides = { "libopeniscsiusr.so" },
	backup = {
		"${usrroot}/etc/iscsi/iscsid.conf",
		"${usrroot}/etc/logrotate.d/iscsiuiolog",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	compat = {
		commands = { "iscsiadm" },
		hints = { dnf = "iscsi-initiator-utils", pacman = "open-iscsi", apt = "open-iscsi" },
	},
	tags = { "c", "cli", "iscsi", "storage", "network" },
	sources = {
		{
			url = "https://github.com/open-iscsi/open-iscsi/archive/refs/tags/" .. version .. ".tar.gz",
			name = "open-iscsi-" .. version .. ".tar.gz",
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/kmod",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/open-isns",
					"zoi:@core/openssl",
					-- The library's manual pages (kernel-doc).
					"zoi:@core/perl",
					"zoi:@core/pkgconf",
					"zoi:@core/systemd",
					"zoi:@core/util-linux",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/glibc",
			"zoi:@core/kmod",
			"zoi:@core/open-isns",
			"zoi:@core/openssl",
			"zoi:@core/systemd:libs",
			"zoi:@core/util-linux:libs",
		},
	},
})

-- Not iscsi.service, which logs in to the targets at boot: restarting it
-- on an upgrade would log out of them, disks in use included.
-- A restart can hang the disks it serves, `/` may be on one.
service({
	units = {
		systemd = { "iscsid.service" },
	},
	restart = false,
})

local src = "open-iscsi-" .. version

function build()
	once.run("built", function()
		-- iscsiadm starts the daemon through systemd when it isn't running.
		sh.run(
			[[
			sed -i 's|^# iscsid.startup = /bin/systemctl start iscsid.socket$|iscsid.startup = /usr/bin/systemctl start iscsid.socket|' \
				"$SRC/etc/iscsid.conf"
			grep -q '^iscsid.startup = ' "$SRC/etc/iscsid.conf"
		]],
			{ SRC = src }
		)
		meson.setup(src, "build", {
			"-Discsi_sbindir=/usr/bin",
			"-Drulesdir=/usr/lib/udev/rules.d",
			"-Disns=enabled",
		})
		meson.compile("build")
	end)
end

function package()
	meson.install("build")
	sh.run([[
		# Each computer needs a name of its own: iscsi-init.service writes it.
		rm "$ROOT/etc/iscsi/initiatorname.iscsi"
		# Passwords go in it.
		chmod 600 "$ROOT/etc/iscsi/iscsid.conf"
	]])
	zlicense(src .. "/COPYING")
	zlicense(src .. "/libopeniscsiusr/COPYING", "COPYING.libopeniscsiusr")
end

function test()
	-- Upstream's tests, then the staged programs. The tests lock the
	-- database and use its directory, which iscsid and iscsiadm make when
	-- they start; the library alone only makes directories in it.
	sh.run(
		[[
		mkdir -p /run/lock /var/lib/iscsi
		meson test -C build --print-errorlogs
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		"$ROOT/usr/bin/iscsiadm" --version | grep -F "$VER"
		"$ROOT/usr/bin/iscsid" --version | grep -F "$VER"
		"$ROOT/usr/bin/iscsi-iname" | grep -q '^iqn\.'
		readelf -d "$ROOT/usr/bin/iscsiadm" | grep -q 'libisns'
		test ! -e "$ROOT/etc/iscsi/initiatorname.iscsi"
		grep -q '^ExecStart=/usr/bin/iscsid ' "$ROOT/usr/lib/systemd/system/iscsid.service"
	]],
		{ VER = version }
	)
	return true
end

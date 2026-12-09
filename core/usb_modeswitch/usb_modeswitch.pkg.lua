local version = ZOI.VERSION or "2.6.3"
local sha512 =
	"21cd6e43071ad70633653e965d611d2ad6d4a17f1323aecfa218bbbe2c2914963dd3fd61eec15861b6861d1fa4b342a9121c5943428dc78e94739e898982662f"
-- Upstream publishes unsigned tarballs. Gentoo and Alpine Linux have not
-- packaged this version yet and Arch Linux pins only sha256, so the sha512
-- was computed from the downloaded file (its sha256 matches Arch Linux's).

-- Arch Linux ships the program and its device database (usb-modeswitch-data)
-- as one package, under a combined version. Upstream releases them
-- separately, with their own versions, so Zoidberg keeps them apart:
-- this package depends on @core/usb-modeswitch-data, which holds the udev
-- rules and the per-device configurations.
metadata({
	name = "usb_modeswitch",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Mode switching tool for USB devices with multiple modes (modems that show up as storage)",
	website = "https://www.draisberghof.de/usb_modeswitch/",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Josua Dietze",
		website = "https://www.draisberghof.de/usb_modeswitch/",
	},
	bins = {
		"usb_modeswitch",
		"usb_modeswitch_dispatcher",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	backup = {
		"${usrroot}/etc/usb_modeswitch.conf",
	},
	tags = { "c", "usb", "modem", "hardware", "mobile-broadband" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bzip2",
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/libusb",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/glibc",
			"zoi:@core/libusb",
			"zoi:@core/systemd",
			"zoi:@core/tcl",
			"zoi:@core/usb-modeswitch-data",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://www.draisberghof.de/usb_modeswitch/usb-modeswitch-$VER.tar.bz2" \
			-o "usb-modeswitch-$VER.tar.bz2"
		echo "$SHA512  usb-modeswitch-$VER.tar.bz2" | sha512sum -c -
		tar -xf "usb-modeswitch-$VER.tar.bz2"
		cd "usb-modeswitch-$VER"
		# As Arch Linux: the programs live in /usr/bin (also in the systemd
		# unit, which Arch leaves to the /usr/sbin symlink).
		sed -i 's|/usr/sbin/usb_mode|/usr/bin/usb_mode|g' \
			usb_modeswitch.conf usb_modeswitch_dispatcher.tcl usb_modeswitch.sh \
			usb_modeswitch@.service
		sed -i 's|^set bindir /usr/sbin$|set bindir /usr/bin|' usb_modeswitch_dispatcher.tcl
	]],
		opts
	)
end

function build()
	-- As Arch Linux: the dispatcher is the Tcl script (run by tclsh), not
	-- the variant linked against jimtcl.
	cmd(
		[[
		cd "usb-modeswitch-$VER"
		make SBINDIR=/usr/bin
	]],
		opts
	)
end

function package()
	-- The Makefile installs the systemd unit only when the build host runs
	-- systemd, so the unit is installed here directly.
	cmd(
		[[
		cd "usb-modeswitch-$VER"
		make \
			DESTDIR="$ROOT" \
			UDEVDIR="$ROOT/usr/lib/udev" \
			SBINDIR="$ROOT/usr/bin" \
			SYSDIR="$ROOT/nonexistent" \
			install
		install -Dm644 "usb_modeswitch@.service" \
			"$ROOT/usr/lib/systemd/system/usb_modeswitch@.service"
	]],
		opts
	)
	zlicense("usb-modeswitch-" .. version .. "/COPYING")
	zdoc("usb-modeswitch-" .. version .. "/README")
	zdoc("usb-modeswitch-" .. version .. "/ChangeLog")
end

function test()
	cmd(
		[[
		test -x "$ROOT/usr/lib/udev/usb_modeswitch"
		test -f "$ROOT/usr/lib/systemd/system/usb_modeswitch@.service"
		if grep -q /usr/sbin "$ROOT/usr/lib/systemd/system/usb_modeswitch@.service"; then
			exit 1
		fi
		# (2.6.3 still reports itself as 2.6.2.)
		"$ROOT/usr/bin/usb_modeswitch" --version | grep -q "usb_modeswitch: handle USB devices"
	]],
		opts
	)
	return true
end

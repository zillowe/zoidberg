local version = ZOI.VERSION or "20261111"
local sha512 =
	"63e827587a57d921af6a62983575282178bbe44b07162198629cc7edd7dccade127100780a2b3f5a1b748357a95a50e03b6b2cf56d86cd76fae77743232df076"
-- Upstream publishes unsigned tarballs. Gentoo and Alpine Linux have not
-- packaged this version yet and Arch Linux pins only sha256, so the sha512
-- was computed from the downloaded file (its sha256 matches Arch Linux's).

-- The device database of @core/usb_modeswitch (Arch Linux ships both in its
-- usb_modeswitch package): udev rules that start the mode switch, and one
-- configuration file per known device.
metadata({
	name = "usb-modeswitch-data",
	repo = "core",
	version = version,
	revision = "1",
	description = "Device database and udev rules for usb_modeswitch",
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
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "usb", "modem", "hardware", "udev", "mobile-broadband" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bzip2",
					"zoi:@core/curl",
					"zoi:@core/make",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		optional = {
			"zoi:@core/usb_modeswitch: the program the udev rules run",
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
			"https://www.draisberghof.de/usb_modeswitch/usb-modeswitch-data-$VER.tar.bz2" \
			-o "usb-modeswitch-data-$VER.tar.bz2"
		echo "$SHA512  usb-modeswitch-data-$VER.tar.bz2" | sha512sum -c -
		tar -xf "usb-modeswitch-data-$VER.tar.bz2"
	]],
		opts
	)
end

function package()
	-- As Arch Linux. The tarball ships the generated udev rules, so the
	-- generator (a Tcl script) does not run.
	cmd(
		[[
		make -C "usb-modeswitch-data-$VER" \
			DESTDIR="$ROOT" \
			RULESDIR="$ROOT/usr/lib/udev/rules.d" \
			install
	]],
		opts
	)
	zlicense("usb-modeswitch-data-" .. version .. "/COPYING")
	zdoc("usb-modeswitch-data-" .. version .. "/README")
	zdoc("usb-modeswitch-data-" .. version .. "/ChangeLog")
end

function test()
	cmd(
		[[
		test -f "$ROOT/usr/lib/udev/rules.d/40-usb_modeswitch.rules"
		grep -q "version $VER" "$ROOT/usr/lib/udev/rules.d/40-usb_modeswitch.rules"
		test -n "$(ls "$ROOT/usr/share/usb_modeswitch")"
	]],
		opts
	)
	return true
end

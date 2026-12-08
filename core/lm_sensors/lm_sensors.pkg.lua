local version = ZOI.VERSION or "3.6.2"
local tag = version:gsub("%.", "-")
local sha512 = "a89ae984814f5224bf621727252042d2b84a5cc5c125dd7024ff1be223e4c269b1e7c23512e56b3f2f38c088d7c6e54df47af51d63740deb09c44f837060695a"
-- Upstream publishes no signature; this is GitHub's archive of the tag. The
-- hash matches Gentoo's Manifest; its sha256 matches Arch Linux's PKGBUILD.

metadata({
	name = "lm_sensors",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Collection of user space tools for general SMBus access and hardware monitoring",
	website = "https://github.com/hramrach/lm-sensors",
	license = "GPL-2.0-only OR LGPL-2.1-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The lm-sensors developers",
		website = "https://github.com/hramrach/lm-sensors",
	},
	bins = { "fancontrol", "healthd", "isadump", "isaset", "pwmconfig", "sensors", "sensors-conf-convert", "sensors-detect" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libsensors.so.5" },
		hints = { pacman = "lm_sensors" },
	},
	provides = { "libsensors.so" },
	backup = { "${usrroot}/etc/sensors3.conf", "${usrroot}/etc/healthd.conf" },
	tags = { "c", "cli", "hardware", "monitoring" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bison",
					"zoi:@core/curl",
					"zoi:@core/flex",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/perl",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/glibc",
		},
		optional = {
			"zoi:@core/perl:for sensor detection and configuration convert",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512, TAG = tag, TOP = "lm-sensors-" .. tag } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors "https://github.com/hramrach/lm-sensors/archive/V$TAG.tar.gz" -o "lm-sensors-$VER.tar.gz"
		echo "$SHA512  lm-sensors-$VER.tar.gz" | sha512sum -c -
	]],
		opts
	)
	cmd(
		[[
		tar -xf "lm-sensors-$VER.tar.gz"
		# As Arch Linux: Arch's configuration directory in the units.
		sed -i 's|/etc/sysconfig|/etc/conf.d|' "$TOP"/prog/detect/sensors-detect \
			"$TOP"/prog/init/sensord.service "$TOP"/prog/init/lm_sensors.service
		sed -i 's/EnvironmentFile=/EnvironmentFile=-/' "$TOP"/prog/init/lm_sensors.service
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "$TOP"
		make PREFIX=/usr
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "$TOP"
		# As Arch Linux, without sensord (it logs to rrdtool, a graphics stack).
		make BUILD_STATIC_LIB=0 PREFIX=/usr SBINDIR=/usr/bin MANDIR=/usr/share/man DESTDIR="$ROOT" install
		install -D -m755 "$PKGLUADIR/files/healthd" "$ROOT/usr/bin/healthd"
		install -D -m644 "$PKGLUADIR/files/healthd.conf" "$ROOT/etc/healthd.conf"
		install -D -m644 -t "$ROOT/usr/lib/systemd/system" "$PKGLUADIR/files/healthd.service" \
			prog/init/lm_sensors.service prog/init/fancontrol.service
	]],
		opts
	)
	zlicense("lm-sensors-" .. tag .. "/COPYING")
	zlicense("lm-sensors-" .. tag .. "/COPYING.LGPL")
end

function test()
	cmd(
		[[
		test -x "$ROOT/usr/bin/sensors"
	]],
		opts
	)
	return true
end

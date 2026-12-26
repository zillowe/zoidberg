local version = ZOI.VERSION or "7.5"
-- The hash matches Gentoo's Manifest and Alpine Linux's APKBUILD (sha512).
local sha512 = "2e4a6d712f33f3efff34184686b893f0205728d4a267fb88a833de7159170a6072b94744c1ae8c6694c99940d9ecaec164e3bd713e49476930dc2144c04b3f8c"

metadata({
	name = "smartmontools",
	repo = "core",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "Control and monitor S.M.A.R.T. enabled ATA, SCSI and NVMe drives",
	website = "https://www.smartmontools.org/",
	git = "https://github.com/smartmontools/smartmontools",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Bruce Allen, Christian Franke and the smartmontools developers",
		website = "https://www.smartmontools.org/",
	},
	bins = { "smartctl", "smartd", "update-smart-drivedb" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "smartctl", "smartd" },
		hints = { dnf = "smartmontools", pacman = "smartmontools" },
	},
	backup = {
		"${usrroot}/etc/conf.d/smartd",
		"${usrroot}/etc/smartd.conf",
	},
	tags = { "cpp", "cli", "storage", "smart", "monitoring" },
	sources = {
		-- The pinned sha512 vouches for the tarball: upstream's signing key is
		-- bound with SHA-1, which Zoi's OpenPGP policy rejects.
		{
			url = {
				"https://github.com/smartmontools/smartmontools/releases/download/RELEASE_"
					.. (version:gsub("%.", "_"))
					.. "/smartmontools-"
					.. version
					.. ".tar.gz",
				"https://downloads.sourceforge.net/sourceforge/smartmontools/smartmontools-" .. version .. ".tar.gz",
			},
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/libcap-ng",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					-- libsystemd for smartd's sd_notify, and systemd.pc for
					-- the unit directory.
					"zoi:@core/systemd",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/libcap-ng",
			"zoi:@core/systemd:libs",
		},
		optional = {
			"zoi:@core/s-nail:for smartd's mail alerts",
			"zoi:@core/curl:for update-smart-drivedb",
			"zoi:@core/gnupg:for update-smart-drivedb to verify the drive database",
		},
	},
})

service({
	units = {
		systemd = { "smartd.service" },
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function build()
	-- Options follow Arch Linux's PKGBUILD.
	cmd(
		[[
		cd "smartmontools-$VER"
		./configure \
			--prefix=/usr \
			--sbindir=/usr/bin \
			--sysconfdir=/etc \
			--with-drivedbdir \
			--with-libcap-ng=yes \
			--with-libsystemd=yes \
			--with-systemdsystemunitdir=/usr/lib/systemd/system \
			--with-systemdenvfile=/etc/conf.d/smartd \
			--with-smartdscriptdir=/usr/share/smartmontools \
			--with-smartdplugindir=/usr/share/smartmontools/smartd_warning.d
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "smartmontools-$VER"
		# As Arch Linux: the unit reads SMARTD_ARGS from /etc/conf.d/smartd.
		sed -i -e "s:sysconfig/smartmontools:conf.d/smartd:g" smartd.service
		sed -i -e "s:smartd_opts:SMARTD_ARGS:g" smartd.service
		make DESTDIR="$ROOT" install
		rm -rf "$ROOT/etc/rc.d"
		install -Dm644 "$PKGLUADIR/files/smartd.conf" "$ROOT/etc/conf.d/smartd"
		test -f "$ROOT/usr/lib/systemd/system/smartd.service"
		grep -q 'SMARTD_ARGS' "$ROOT/usr/lib/systemd/system/smartd.service"
	]],
		opts
	)

	-- make install already puts AUTHORS, NEWS, README and the example
	-- smartd.conf into /usr/share/doc/smartmontools.
	zlicense("smartmontools-" .. version .. "/COPYING")
end

function test()
	cmd(
		[[
		"$ROOT/usr/bin/smartctl" --version | grep -F "smartctl $VER"
		"$ROOT/usr/bin/smartd" --version | grep -F "smartd $VER"
		test -f "$ROOT/usr/share/smartmontools/drivedb.h"
	]],
		opts
	)
	return true
end

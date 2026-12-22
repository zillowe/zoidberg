local version = ZOI.VERSION or "2.5.13"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the v2.5.13 tag (Arch Linux builds the same tag from
-- git; upstream signs nothing). The hash matches Alpine Linux's APKBUILD
-- and Fedora's sources file (sha512).
local sha512 =
	"3efa93be0dc72db4d761305202674e65635eb4493b68607ee46be56e8720d12a429cf7e628c248f871d667b0c6e4a23db27174e24d861f814138146a176bd670"

-- Intel's Linux Thermal Daemon: keeps Intel CPUs and laptops out of thermal
-- throttling with RAPL, P-states, powerclamp and the platform's thermal
-- tables, built as Arch Linux builds it (GDBus, libxml2, UPower for the
-- power source, libevdev for lid and tablet-mode events, the D-Bus policy
-- in /usr/share), with its systemd unit.
-- Intel x86 only upstream (it reads Intel MSRs and refuses to start on
-- other CPUs); Arch Linux builds it for x86_64 only, and so does this
-- recipe (platforms below; an arm64 build would not be useful).
-- A drop-in skips the unit on other CPUs (files/50-parlex-intel-only.conf),
-- so the desktops can enable it everywhere without a failed unit on AMD.

metadata({
	name = "thermald",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Linux Thermal Daemon for Intel processors",
	website = "https://github.com/intel/thermal_daemon",
	git = "https://github.com/intel/thermal_daemon",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Intel and the thermal_daemon contributors",
		website = "https://github.com/intel/thermal_daemon",
	},
	bins = { "thermald" },
	backup = { "${usrroot}/etc/thermald/thermal-cpu-cdev-order.xml" },
	scope = "system",
	scopes = { "system" },
	-- x86 only (Intel CPUs).
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "thermald" },
		hints = { dnf = "thermald", pacman = "thermald", apt = "thermald" },
	},
	tags = { "c++", "daemon", "thermal", "power", "intel" },
	sources = {
		{
			url = "https://github.com/intel/thermal_daemon/archive/v" .. version .. ".tar.gz",
			name = "thermald-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/autoconf",
					"zoi:@core/autoconf-archive",
					"zoi:@core/automake",
					"zoi:@core/gcc",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gtk-doc",
					"zoi:@core/libtool",
					"zoi:@core/libxml2",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/systemd",
					"zoi:@main/libevdev",
					"zoi:@main/upower:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/libxml2",
			"zoi:@core/systemd",
			"zoi:@main/libevdev",
			"zoi:@main/upower",
		},
	},
})

local src = "thermal_daemon-" .. version

function prepare()
	once.run("prepared", function()
		sh.run([[cd "$SRC" && NO_CONFIGURE=1 ./autogen.sh]], { SRC = src })
	end)
end

function build()
	sh.run(
		[[
		cd "$SRC"
		./configure \
			--prefix=/usr \
			--sysconfdir=/etc \
			--with-dbus-sys-dir=/usr/share/dbus-1/system.d \
			--localstatedir=/var \
			--sbindir=/usr/bin
		make -j"$(nproc)"
	]],
		{ SRC = src }
	)
end

function package()
	sh.run([[make -C "$SRC" DESTDIR="$ROOT" install]], { SRC = src })
	zcp(
		"${pkgluadir}/files/50-parlex-intel-only.conf",
		"${usrroot}/usr/lib/systemd/system/thermald.service.d/50-parlex-intel-only.conf"
	)
	zlicense(src .. "/COPYING")
end

function test()
	sh.run(
		[[
		"$ROOT/usr/bin/thermald" --version | grep -F "$VER"
		test -f "$ROOT/usr/lib/systemd/system/thermald.service"
		grep -q '^ExecCondition=' "$ROOT/usr/lib/systemd/system/thermald.service.d/50-parlex-intel-only.conf"
		test -f "$ROOT/usr/share/dbus-1/system.d/org.freedesktop.thermald.conf"
		readelf -d "$ROOT/usr/bin/thermald" | grep -q 'libupower-glib'
		ls "$ROOT"/usr/share/man/man8/thermald.8* >/dev/null
	]],
		{ VER = version }
	)
	return true
end

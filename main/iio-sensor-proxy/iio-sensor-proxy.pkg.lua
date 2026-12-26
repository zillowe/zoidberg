local version = ZOI.VERSION or "3.9"
local meson = REQUIRE("meson")
local sh = REQUIRE("sh")
-- GitLab's archive of the 3.9 tag (upstream publishes no other tarball and
-- signs nothing; Arch Linux builds the git tag). The hash matches Alpine
-- Linux's APKBUILD (sha512).
local sha512 =
	"a89c842f8db2a1a36c1c7c990434bb57fd905224459170cba2ec56e79f1272acc4cac4221937704d5e9247f957d86fde716d25e2d1ccb80d88fa643b47edfda6"

-- Proxies IIO sensors (accelerometer, ambient light, compass, proximity)
-- to D-Bus for screen rotation and automatic brightness, as Arch Linux
-- builds it (units and udev rules in /usr/lib, D-Bus configuration under
-- /usr/share), with Qualcomm Snapdragon Sensor Core support through
-- libssc (@main/libssc, -Dssc-support=enabled, as Arch Linux). Difference from
-- Arch Linux:
-- - Upstream's integration tests are built and run (-Dtests=true, with
--   Arch Linux's checkdepends: python-dbusmock, PyGObject, psutil and
--   umockdev's typelib); Arch Linux leaves the option at its default (off).

metadata({
	name = "iio-sensor-proxy",
	repo = "main",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "IIO accelerometer, light, compass and proximity sensors to D-Bus proxy",
	website = "https://gitlab.freedesktop.org/hadess/iio-sensor-proxy",
	git = "https://gitlab.freedesktop.org/hadess/iio-sensor-proxy",
	license = "GPL-3.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Bastien Nocera and the iio-sensor-proxy contributors",
		website = "https://gitlab.freedesktop.org/hadess/iio-sensor-proxy",
	},
	bins = { "monitor-sensor" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "monitor-sensor" },
		hints = { dnf = "iio-sensor-proxy", pacman = "iio-sensor-proxy", apt = "iio-sensor-proxy" },
	},
	tags = { "c", "daemon", "dbus", "sensors", "hardware" },
	sources = {
		{
			-- GitLab there may send the archive with another compression, which
			-- fails the hash; Void Linux keeps the original.
			url = {
				"https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/archive/"
					.. version
					.. "/iio-sensor-proxy-"
					.. version
					.. ".tar.gz",
				"https://sources.voidlinux.org/iio-sensor-proxy-"
					.. version
					.. "/iio-sensor-proxy-"
					.. version
					.. ".tar.gz",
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
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/libgudev",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/polkit",
					"zoi:@core/systemd",
					"zoi:@main/libssc:dev",
					-- The integration tests.
					"zoi:@core/python",
					"zoi:@core/python/psutil",
					"zoi:@core/umockdev",
					"zoi:@main/python/pygobject",
					"zoi:@main/python/python-dbusmock",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/libgudev",
			"zoi:@core/polkit",
			"zoi:@core/systemd",
			"zoi:@main/libssc",
		},
	},
})

local src = "iio-sensor-proxy-" .. version

function build()
	meson.setup(src, "build", {
		"-Dsystemdsystemunitdir=/usr/lib/systemd/system",
		"-Dudevrulesdir=/usr/lib/udev/rules.d",
		"--sysconfdir=/usr/share",
		"-Dssc-support=enabled",
		"-Dgtk-tests=false",
		"-Dtests=true",
	})
	meson.compile("build")
end

function package()
	meson.install("build")
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's integration tests (umockdev mocks the IIO devices, the
	-- buses are python-dbusmock's), then the staged files. Two of them
	-- need the kernel's QRTR sockets, which a build machine may not have.
	sh.run([[
		if python3 -c 'import socket as s; s.socket(42, s.SOCK_DGRAM)' 2>/dev/null; then
			meson test -C build --print-errorlogs
		else
			meson test -C build --print-errorlogs $(meson test -C build --no-rebuild --list |
				sed -n 's/.*\(Tests\.test_\)/\1/p' | grep -vx 'Tests.test_ssc_\(light\|compass\)')
		fi
		test -x "$ROOT/usr/lib/iio-sensor-proxy"
		readelf -d "$ROOT/usr/lib/iio-sensor-proxy" | grep -q 'libssc'
		test -x "$ROOT/usr/bin/monitor-sensor"
		test -f "$ROOT/usr/lib/systemd/system/iio-sensor-proxy.service"
		ls "$ROOT"/usr/lib/udev/rules.d/*iio-sensor-proxy.rules >/dev/null
		test -f "$ROOT/usr/share/dbus-1/system.d/net.hadess.SensorProxy.conf"
	]])
	return true
end

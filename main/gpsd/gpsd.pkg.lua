local version = ZOI.VERSION or "3.28"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (Savannah); the hash is the one Arch Linux's
-- PKGBUILD lists (SHA256), and the tarball is checked against its
-- signature. Releases are signed by Gary E. Miller's 2023 key (the one
-- Gentoo verifies gpsd with, openpgp-keys-garyemiller); Arch Linux lists
-- his 2018 key, which expired in 2023, and does not check the signature.
local sha256 = "72f7937f36d98fb348e9fa044ad1e72955982ec5938609b18e4ee7c9e04f83f2"
local signing_keys = {
	"1256D5A74A01B8145593C41EADA54A78FC147EEE", -- Gary E. Miller
}

-- gpsd, the GPS service daemon, with its clients (cgps, gpsmon, gpspipe,
-- gpsctl, the Python tools and the xgps GUIs), libgps (C and C++), the
-- Python module and the Qt client library, as Arch Linux builds it with
-- SCons: systemd socket activation, the D-Bus export, USB and Bluetooth
-- devices, PPS (@main/pps-tools), Qgpsmm against Qt 5 (qt_versioned=5),
-- programs in /usr/bin, and Arch Linux's udev hotplug rule, systemd units,
-- desktop entries and /etc/default/gpsd. Two differences: the privilege
-- group is dialout, the group Parlex's udev gives serial devices (Arch
-- Linux's is uucp), and the manual pages are built (asciidoctor,
-- @core/asciidoctor, is packaged; Arch Linux builds without it). Plasma's
-- GPS geolocation engine (@main/kde/plasma5support) uses libgps. Split:
--   main: the daemon, clients, libgps, the Python module, units and rules
--   qt:   libQgpsmm (the Qt 5 client library; Arch Linux's qt5-base
--         optional dependency)
--   dev:  headers, .so links and pkg-config files

metadata({
	name = "gpsd",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "GPS daemon and library to support USB/serial GPS devices",
	long_description = "Reads GPS and other satellite navigation receivers and passes their position on to programs. xgps shows the position, speed and the satellites in view.",
	categories = { "system" },
	website = "https://gpsd.gitlab.io/gpsd/",
	git = "https://gitlab.com/gpsd/gpsd",
	license = "BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Eric S. Raymond, Gary E. Miller and the gpsd contributors",
		website = "https://gpsd.gitlab.io/gpsd/",
	},
	sub_packages = { "main", "qt", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "gpsd", "gpsdctl", "gpsinit", "cgps", "gpsmon", "gpspipe", "gpsctl", "gpsdecode", "gpxlogger", "gpsfake", "gpsprof", "ubxtool", "xgps", "xgpsspeed" },
		qt = {},
		dev = {},
	},
	sub_provides = {
		main = { "libgps.so" },
		qt = { "libQgpsmm.so" },
		dev = {},
	},
	backup = { "${usrroot}/etc/default/gpsd" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libgps.so.33" },
			commands = { "gpsd", "gpspipe" },
			hints = { dnf = "gpsd", pacman = "gpsd", apt = "gpsd" },
		},
	},
	tags = { "c", "daemon", "gps", "location", "library" },
	sources = {
		{
			url = "https://download-mirror.savannah.gnu.org/releases/gpsd/gpsd-" .. version .. ".tar.gz",
			sha256 = sha256,
			sig = ".sig",
			keys = signing_keys,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/asciidoctor",
					"zoi:@core/bluez:dev",
					"zoi:@core/dbus",
					"zoi:@core/gcc",
					"zoi:@core/libusb",
					"zoi:@core/ncurses",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/python/pyserial",
					"zoi:@core/python/setuptools",
					"zoi:@core/scons",
					"zoi:@core/systemd",
					"zoi:@main/gnome/gtk3",
					"zoi:@main/kde/qt5/base:dev",
					"zoi:@main/pps-tools:dev",
					"zoi:@main/python/pycairo",
					"zoi:@main/python/pygobject",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/bluez:libs",
					"zoi:@core/dbus",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/libusb",
					"zoi:@core/ncurses",
					"zoi:@core/python",
				},
				optional = {
					"zoi:@core/python/pyserial: the GUI frontends and ubxtool on serial ports",
					"zoi:@main/gnome/gtk3: the GUI frontends (xgps, xgpsspeed)",
					"zoi:@main/python/pycairo: the GUI frontends",
					"zoi:@main/python/pygobject: the GUI frontends",
				},
			},
			qt = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@main/gpsd",
					"zoi:@main/kde/qt5/base",
				},
			},
			dev = {
				required = {
					"zoi:@main/gpsd",
				},
				optional = {
					"zoi:@main/gpsd:qt: Qgpsmm",
				},
			},
		},
	},
})

-- The socket starts gpsd.service when a client connects.
service({
	units = {
		systemd = { "gpsd.socket" },
	},
})

local src = "gpsd-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/lib*.so",
	"usr/lib/libQgpsmm.prl",
	"usr/lib/pkgconfig",
}
local qt_files = {
	"usr/lib/libQgpsmm.so.*",
}

--- Runs SCons on `target` with the options Arch Linux builds and installs
--- with (installing into the staged root, which is only set in package()).
local function scons(target)
	sh.run(
		[[
		cd "$SRC"
		export LINKFLAGS="$LDFLAGS" DESTDIR="${ROOT:-}"
		sp="$(python -c "import sysconfig; print(sysconfig.get_path('platlib'))")"
		scons prefix=/usr \
			systemd=yes \
			gpsd_group=dialout \
			python_libdir="$sp" \
			sbindir=/usr/bin \
			qt_versioned=5 \
			manbuild=yes \
			$TARGET
	]],
		{ SRC = src, TARGET = target }
	)
end

function build()
	once.run("built", function()
		-- As Arch Linux, both: only the default targets make the files from
		-- templates, such as the systemd units.
		scons("")
		scons("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	scons("install")
	sh.run(
		[[
		cd "$SRC"
		# As Arch Linux: gpsinit, the defaults file, the udev hotplug rule,
		# the desktop entries and the systemd units.
		install -Dm755 gpsinit -t "$ROOT/usr/bin"
		install -Dm644 "$PKGLUADIR/files/gpsd.conf" "$ROOT/etc/default/gpsd"
		install -Dm644 "gpsd-$VER/gpsd.rules" "$ROOT/usr/lib/udev/rules.d/25-gpsd-usb.rules"
		install -Dm755 gpsd.hotplug -t "$ROOT/usr/lib/udev"
		sed -e 's|/local||' -i packaging/X11/*.desktop
		install -Dm644 packaging/X11/*.desktop -t "$ROOT/usr/share/applications"
		install -Dm644 "gpsd-$VER/systemd/gpsd.service" "gpsd-$VER/systemd/gpsd.socket" \
			"gpsd-$VER/systemd/gpsdctl@.service" -t "$ROOT/usr/lib/systemd/system"
	]],
		{ SRC = src, VER = version }
	)
	if sub == "main" then
		files.remove(dev_files)
		files.remove(qt_files)
	elseif sub == "qt" then
		files.keep(qt_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged decoder turns an NMEA sentence into gpsd's JSON, and
		-- the staged Python module loads.
		main = [[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			test -e "$ROOT/usr/lib/libgps.so.33"
			"$ROOT/usr/bin/gpsd" -V | grep -F "$VER"
			readelf -d "$ROOT/usr/bin/gpsd" | grep -q 'libdbus-1'
			readelf -d "$ROOT/usr/bin/gpsd" | grep -q 'libusb-1'
			readelf -d "$ROOT/usr/bin/gpsd" | grep -q 'libbluetooth'
			echo '$GPGGA,123519,4807.038,N,01131.000,E,1,08,0.9,545.4,M,46.9,M,,*47' \
				| "$ROOT/usr/bin/gpsdecode" | grep -q '"class":"GGA"\|"class":"TPV"'
			sp="$(python -c "import sysconfig; print(sysconfig.get_path('platlib'))")"
			PYTHONPATH="$ROOT$sp" python -c 'import gps; print(gps.__version__)' | grep -F "$VER"
			test -f "$ROOT/usr/lib/systemd/system/gpsd.socket"
			grep -qE "^ExecStart=/usr/s?bin/gpsd" "$ROOT/usr/lib/systemd/system/gpsd.service"
			test -f "$ROOT/usr/lib/udev/rules.d/25-gpsd-usb.rules"
			test -f "$ROOT/etc/default/gpsd"
			ls "$ROOT"/usr/share/man/man8/gpsd.8* >/dev/null
			test ! -e "$ROOT/usr/include"
		]],
		qt = [[
			readelf -d "$(ls "$ROOT"/usr/lib/libQgpsmm.so.* | head -1)" | grep -q 'libQt5Network'
		]],
		dev = [[
			test -f "$ROOT/usr/include/gps.h"
			test -f "$ROOT/usr/include/libgpsmm.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libgps)" = "$VER"
			test -L "$ROOT/usr/lib/libgps.so"
		]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end

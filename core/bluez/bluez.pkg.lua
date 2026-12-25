local version = ZOI.VERSION or "5.88"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The kernel.org release tarball; the hash matches Alpine Linux's APKBUILD
-- (sha512). kernel.org signs the uncompressed tar (.tar.sign), which Zoi
-- cannot verify against the compressed download; Arch Linux builds the git
-- tag, without signature checking.
local sha512 =
	"5ec4442c78b788b1ea319df90752a1031776b937197859108a01fbda80e24a6c7d9c8203315fdf6191cdb762b6410bce837bf9a56b89bfc1e496c319149358e0"

-- The Linux Bluetooth protocol stack, built and split as Arch Linux's bluez
-- packages: options as Arch's PKGBUILD (btpclient, MIDI, Sixaxis, mesh,
-- hid2hci, experimental plugins, data files, the system's ELL, the library
-- and the deprecated tools), the extra tools and their manual pages that
-- `make install` leaves out, Arch's btusb option (files/) and crypto_user
-- loaded at boot. Sub-packages:
--   main:             bluetoothd, its configuration, units and D-Bus files
--   utils:            bluetoothctl, btmon, btmgmt, mpris-proxy and the other
--                     tools (Arch's bluez-utils)
--   libs:             libbluetooth.so.3 (Arch's bluez-libs)
--   dev:              its headers, libbluetooth.so and pkg-config file (in
--                     Arch's bluez-libs)
--   obex:             obexd, the OBEX file transfer daemon, and its tools
--   mesh:             bluetooth-meshd and the mesh tools
--   hid2hci:          the udev helper that switches HID proxy adapters to HCI
--   deprecated-tools: hciconfig, hcitool, rfcomm, sdptool and the others
--   cups:             the CUPS backend for Bluetooth printers (Arch's
--                     bluez-cups), with @main/cups

metadata({
	name = "bluez",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Daemons, tools and library of the Linux Bluetooth protocol stack",
	website = "https://www.bluez.org/",
	git = "https://git.kernel.org/pub/scm/bluetooth/bluez.git",
	-- The daemon and tools GPL-2.0-or-later (Arch Linux: GPL-2.0-only), the
	-- library LGPL-2.1-or-later.
	license = "GPL-2.0-or-later AND LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Marcel Holtmann, Luiz Augusto von Dentz and the BlueZ contributors",
		website = "https://www.bluez.org/",
	},
	sub_packages = {
		"main",
		"utils",
		"libs",
		"dev",
		"obex",
		"mesh",
		"hid2hci",
		"deprecated-tools",
		"cups",
	},
	main_subs = { "main" },
	sub_bins = {
		main = {},
		utils = { "bluetoothctl", "btattach", "btmgmt", "btmon", "l2ping", "mpris-proxy" },
		libs = {},
		dev = {},
		obex = { "obexctl" },
		mesh = { "mesh-cfgclient" },
		hid2hci = {},
		["deprecated-tools"] = { "hciattach", "hciconfig", "hcitool", "rfcomm", "sdptool" },
		cups = {},
	},
	sub_provides = {
		main = {},
		utils = {},
		libs = { "libbluetooth.so" },
		dev = {},
		obex = {},
		mesh = {},
		hid2hci = {},
		["deprecated-tools"] = {},
		cups = {},
	},
	sub_backup = {
		main = {
			"${usrroot}/etc/bluetooth/main.conf",
			"${usrroot}/etc/bluetooth/input.conf",
			"${usrroot}/etc/bluetooth/network.conf",
		},
		utils = {},
		libs = {},
		dev = {},
		obex = {},
		mesh = { "${usrroot}/etc/bluetooth/mesh-main.conf" },
		hid2hci = {},
		["deprecated-tools"] = {},
		cups = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		utils = {
			commands = { "bluetoothctl" },
			hints = { dnf = "bluez", pacman = "bluez-utils", apt = "bluez" },
		},
		libs = {
			libs = { "libbluetooth.so.3" },
			hints = { dnf = "bluez-libs", pacman = "bluez-libs", apt = "libbluetooth3" },
		},
	},
	tags = { "c", "bluetooth", "daemon", "wireless", "library" },
	sources = {
		{
			url = {
				"https://www.kernel.org/pub/linux/bluetooth/bluez-" .. version .. ".tar.xz",
				"https://mirrors.kernel.org/pub/linux/bluetooth/bluez-" .. version .. ".tar.xz",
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
					"zoi:@core/alsa/lib:dev",
					"zoi:@core/dbus",
					"zoi:@core/ell",
					"zoi:@core/gcc",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/json-c",
					"zoi:@core/libical:dev",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					-- rst2man, for the manual pages
					"zoi:@core/python/docutils",
					"zoi:@core/python/pygments",
					"zoi:@core/readline",
					"zoi:@core/systemd",
					-- the CUPS backend (its directory comes from cups.pc)
					"zoi:@main/cups:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/alsa/lib",
					"zoi:@core/dbus",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/systemd:libs",
				},
			},
			utils = {
				required = {
					"zoi:@core/dbus",
					"zoi:@core/ell",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/readline",
					"zoi:@core/systemd:libs",
				},
				optional = {
					"zoi:@core/perl:for parse_companies.pl",
				},
			},
			libs = {
				required = {
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@core/bluez:libs",
				},
			},
			obex = {
				required = {
					"zoi:@core/dbus",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libical",
					"zoi:@core/readline",
					"zoi:@core/systemd:libs",
				},
			},
			mesh = {
				required = {
					"zoi:@core/ell",
					"zoi:@core/glibc",
					"zoi:@core/json-c",
					"zoi:@core/readline",
				},
			},
			hid2hci = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/systemd:libs",
				},
			},
			["deprecated-tools"] = {
				required = {
					"zoi:@core/dbus",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/json-c",
					"zoi:@core/readline",
					"zoi:@core/systemd:libs",
				},
			},
			cups = {
				required = {
					"zoi:@core/dbus",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@main/cups",
				},
			},
		},
	},
})

-- Not bluetooth-mesh.service (in mesh): it takes the adapter from
-- bluetooth.service.
service({
	units = {
		systemd = { "bluetooth.service" },
	},
})

local src = "bluez-" .. version

-- The files of each sub-package but utils, which gets the rest (as Arch
-- Linux's _install lists them).
local split = {
	main = {
		"etc/bluetooth/main.conf",
		"etc/bluetooth/input.conf",
		"etc/bluetooth/network.conf",
		"usr/lib/bluetooth/bluetoothd",
		"usr/lib/systemd/system/bluetooth.service",
		"usr/share/dbus-1/system-services/org.bluez.service",
		"usr/share/dbus-1/system.d/bluetooth.conf",
		"usr/share/man/man8/bluetoothd.8*",
		"usr/share/doc/bluez",
		"usr/lib/modprobe.d/bluetooth-usb.conf",
		"usr/lib/modules-load.d/bluez.conf",
	},
	libs = { "usr/lib/libbluetooth.so.*" },
	dev = { "usr/include/bluetooth", "usr/lib/libbluetooth.so", "usr/lib/pkgconfig" },
	obex = {
		"usr/bin/obexctl",
		"usr/bin/obex-client-tool",
		"usr/bin/obex-server-tool",
		"usr/lib/bluetooth/obexd",
		"usr/lib/systemd/user/obex.service",
		"usr/lib/systemd/user/dbus-org.bluez.obex.service",
		"usr/share/dbus-1/services/org.bluez.obex.service",
		"usr/share/dbus-1/system.d/obex.conf",
		"usr/share/man/man5/org.bluez.obex*.5*",
	},
	mesh = {
		"etc/bluetooth/mesh-main.conf",
		"usr/bin/mesh-cfgclient",
		"usr/bin/mesh-cfgtest",
		"usr/lib/bluetooth/bluetooth-meshd",
		"usr/lib/systemd/system/bluetooth-mesh.service",
		"usr/share/dbus-1/system-services/org.bluez.mesh.service",
		"usr/share/dbus-1/system.d/bluetooth-mesh.conf",
		"usr/share/man/man8/bluetooth-meshd.8*",
	},
	hid2hci = { "usr/lib/udev", "usr/share/man/man1/hid2hci.1*" },
	["deprecated-tools"] = {
		"usr/bin/ciptool",
		"usr/bin/hciattach",
		"usr/bin/hciconfig",
		"usr/bin/hcitool",
		"usr/bin/meshctl",
		"usr/bin/rfcomm",
		"usr/bin/sdptool",
		"usr/share/man/man1/ciptool.1*",
		"usr/share/man/man1/hciattach.1*",
		"usr/share/man/man1/hciconfig.1*",
		"usr/share/man/man1/hcitool.1*",
		"usr/share/man/man1/rfcomm.1*",
		"usr/share/man/man1/sdptool.1*",
		"usr/share/man/man7/rfcomm.7*",
	},
	cups = { "usr/lib/cups/backend/bluetooth" },
}

function build()
	once.run("built", function()
		-- Options follow Arch Linux's PKGBUILD. libical 4 keeps the vCal
		-- parser in its own library, which bluez's configure does not add.
		sh.run(
			[[
			cd "$SRC"
			ICAL_LIBS="-lical -licalvcal" ./configure \
				--prefix=/usr \
				--mandir=/usr/share/man \
				--sysconfdir=/etc \
				--localstatedir=/var \
				--libexecdir=/usr/lib \
				--with-dbusconfdir=/usr/share \
				--enable-btpclient \
				--enable-midi \
				--enable-sixaxis \
				--enable-mesh \
				--enable-hid2hci \
				--enable-experimental \
				--enable-datafiles \
				--enable-external-ell \
				--enable-library \
				--enable-deprecated \
				--enable-cups \
				--disable-static
			# With --enable-external-ell, bluez's own rule writes an empty
			# ell/ell.h, which hides ell's from what is compiled after it.
			mkdir -p ell
			echo "#include </usr/include/ell/ell.h>" > ell/ell.h
		]],
			{ SRC = src }
		)
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run(
		[[
		cd "$SRC"
		rm -f "$ROOT"/usr/lib/libbluetooth.la "$ROOT"/usr/lib/bluetooth/plugins/*.la
		# As Arch Linux: the tools `make install` leaves out (FS#41132,
		# FS#41687, FS#42716), btpclient and the manual pages of the tools.
		find tools client/btpclient -type f -perm -755 -not -path '*/.libs/*' \
			-exec install -Dm755 -t "$ROOT/usr/bin" {} +
		find doc -type f -regex '.*\.[1-8]' | while read -r page; do
			install -Dm644 "$page" "$ROOT/usr/share/man/man${page##*.}/${page##*/}"
		done
		# The D-Bus API documentation, as Arch Linux.
		install -dm755 "$ROOT/usr/share/doc/bluez/dbus-apis"
		cp -a doc/*.txt "$ROOT/usr/share/doc/bluez/dbus-apis/"
		# As Arch Linux: btusb reset by default (modprobe.d), and crypto_user
		# loaded at boot (some functions need it, kernel bug 196621).
		install -Dm644 "$PKGLUADIR/files/bluetooth.modprobe" "$ROOT/usr/lib/modprobe.d/bluetooth-usb.conf"
		install -dm755 "$ROOT/usr/lib/modules-load.d"
		echo crypto_user > "$ROOT/usr/lib/modules-load.d/bluez.conf"
	]],
		{ SRC = src }
	)

	if sub == "utils" then
		local others = {}
		for name, paths in pairs(split) do
			if name ~= "utils" then
				for _, path in ipairs(paths) do
					table.insert(others, path)
				end
			end
		end
		files.remove(others)
		-- Leave no empty directories of the other sub-packages behind.
		sh.run([[find "$ROOT" -mindepth 1 -depth -type d -empty -delete]])
	else
		files.keep(split[sub])
	end
	-- bluetooth.service wants ConfigurationDirectoryMode=0555; files.keep
	-- makes the directory again, with the default mode.
	sh.run([[if [ -d "$ROOT/etc/bluetooth" ]; then chmod 555 "$ROOT/etc/bluetooth"; fi]])

	if sub == "libs" or sub == "dev" then
		zlicense(src .. "/COPYING.LIB")
	else
		zlicense(src .. "/COPYING")
	end
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "main" then
		-- Upstream's unit tests, as Arch Linux runs them.
		autotools.check(src)
	end
	local checks = {
		main = [[
			"$ROOT/usr/lib/bluetooth/bluetoothd" --version | grep -Fx "$VER"
			test -f "$ROOT/usr/lib/systemd/system/bluetooth.service"
			test "$(stat -c %a "$ROOT/etc/bluetooth")" = 555
		]],
		utils = [[
			"$ROOT/usr/bin/bluetoothctl" --version | grep -F "$VER"
			test -x "$ROOT/usr/bin/btmon"
			test -x "$ROOT/usr/bin/btmgmt"
			ls "$ROOT"/usr/share/man/man1/bluetoothctl.1* >/dev/null
		]],
		libs = [[
			test -e "$ROOT/usr/lib/libbluetooth.so.3"
		]],
		dev = [[
			test -f "$ROOT/usr/include/bluetooth/bluetooth.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" bluez
		]],
		obex = [[
			# It has no --version.
			"$ROOT/usr/lib/bluetooth/obexd" --help | grep -Fe --system-bus
			readelf -d "$ROOT/usr/lib/bluetooth/obexd" | grep -q libical
		]],
		mesh = [[
			test -x "$ROOT/usr/lib/bluetooth/bluetooth-meshd"
			test -f "$ROOT/usr/share/dbus-1/system.d/bluetooth-mesh.conf"
		]],
		hid2hci = [[
			test -x "$ROOT/usr/lib/udev/hid2hci"
			ls "$ROOT"/usr/lib/udev/rules.d/*hid2hci.rules >/dev/null
		]],
		["deprecated-tools"] = [[
			test -x "$ROOT/usr/bin/hciconfig"
			test -x "$ROOT/usr/bin/rfcomm"
		]],
		-- The backend is where CUPS looks for it and talks to bluetoothd
		-- over D-Bus.
		cups = [[
			test -x "$ROOT/usr/lib/cups/backend/bluetooth"
			readelf -d "$ROOT/usr/lib/cups/backend/bluetooth" | grep -q 'NEEDED.*\[libdbus-1\.so'
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end

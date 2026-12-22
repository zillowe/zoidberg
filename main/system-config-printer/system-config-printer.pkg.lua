local version = ZOI.VERSION or "1.5.18"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (GitHub release asset); the hash matches
-- Gentoo's Manifest and Alpine Linux's APKBUILD (SHA512), and the tarball
-- is checked against its signature, made with the key Arch Linux lists
-- (Zdenek Dohnal's, the key @main/cups uses).
local sha512 =
	"33dc9c52d92f4234e055fb10a99cadd58424dcdb62554797b44bdd5319f1c3662bd2fa33417ac3a3f5ec51216d64e81e1897f3e671eb49f6be34057d7c38f3f4"
local signing_keys = { "7082A0A50A2E92640F3880E0E4522DCC9B246FF7" }

-- system-config-printer, the CUPS printer configuration tool and status
-- applet, with its D-Bus service (scp-dbus-service) and the cupshelpers
-- Python module, as Arch Linux builds it: its two patches (patches/: the
-- Python module installed into the staged root, and upstream's fix for
-- regenerating the build system with current gettext), the build system
-- regenerated, the udev rules and helper for USB printers, the systemd
-- unit, the CUPS backend in /usr/lib/cups, the Python files compiled, and
-- the D-Bus policy in /usr/share/dbus-1 (as Arch Linux moves it). Plasma's
-- printer settings (@main/kde/print-manager) detect printer drivers with
-- its D-Bus service. SMB printer browsing (pysmbc) is optional, as in
-- Arch Linux. Upstream's tests need a running CUPS server (Arch Linux does
-- not run them); test() checks the staged files and modules.

metadata({
	name = "system-config-printer",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "A CUPS printer configuration tool and status applet",
	website = "https://github.com/OpenPrinting/system-config-printer",
	git = "https://github.com/OpenPrinting/system-config-printer",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Tim Waugh, Zdenek Dohnal and OpenPrinting",
		website = "https://openprinting.github.io/",
	},
	bins = { "system-config-printer", "system-config-printer-applet", "install-printerdriver", "scp-dbus-service" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "system-config-printer" },
		hints = { dnf = "system-config-printer", pacman = "system-config-printer", apt = "system-config-printer" },
	},
	tags = { "python", "gtk", "printing", "cups", "desktop" },
	sources = {
		{
			url = "https://github.com/OpenPrinting/system-config-printer/releases/download/v"
				.. version
				.. "/system-config-printer-"
				.. version
				.. ".tar.xz",
			sha512 = sha512,
			sig = ".asc",
			keys = signing_keys,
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
					"zoi:@core/docbook-xsl",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2:devel",
					"zoi:@core/libsecret",
					"zoi:@core/libusb",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/python/setuptools",
					"zoi:@core/systemd",
					"zoi:@core/systemd:libs",
					"zoi:@core/xmlto",
					"zoi:@main/cups:dev",
					"zoi:@main/desktop-file-utils",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/libusb",
			"zoi:@core/python",
			"zoi:@core/systemd:libs",
			"zoi:@main/cups:libs",
			"zoi:@main/gdk-pixbuf2",
			"zoi:@main/gnome/gtk3",
			"zoi:@main/libnotify",
			"zoi:@main/pango",
			"zoi:@main/python/dbus-python",
			"zoi:@main/python/pycairo",
			"zoi:@main/python/pycups",
			"zoi:@main/python/pygobject",
		},
		optional = {
			"zoi:@core/libsecret: password management",
			"zoi:@main/cups-pk-helper: PolicyKit helper to configure cups with fine-grained privileges",
			"zoi:@main/python/pysmbc: SMB printer browsing",
		},
	},
	test = {
		required = {
			"zoi:@main/python/dbus-python",
			"zoi:@main/python/pycairo",
			"zoi:@main/python/pygobject",
			"zoi:@main/python/pycups",
			"zoi:@main/python/pysmbc",
		},
	},
})

local src = "system-config-printer-" .. version

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			patch -Np1 -i "$PKGLUADIR/patches/makefile-am-fix-setup-py-install.patch"
			patch -Np1 -i "$PKGLUADIR/patches/0001-fix-bootstrap.patch"
			autoreconf -vfi
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		sh.run(
			[[
			cd "$SRC"
			./configure --prefix=/usr \
				--sbindir=/usr/bin \
				--sysconfdir=/etc \
				--with-systemdsystemunitdir=/usr/lib/systemd/system \
				--with-udevdir=/usr/lib/udev \
				--with-udev-rules \
				--with-cups-serverbin-dir=/usr/lib/cups
			make -j"$(nproc)"
		]],
			{ SRC = src }
		)
	end)
end

function package()
	sh.run(
		[[
		make -C "$SRC" DESTDIR="$ROOT" install
		# As Arch Linux: the Python files compiled, and the D-Bus policy
		# where packages keep it.
		find "$ROOT" -name '*.py' -exec python -m py_compile {} +
		find "$ROOT" -name '*.py' -exec python -O -m py_compile {} +
		install -dm755 "$ROOT/usr/share/dbus-1/system.d"
		mv "$ROOT"/etc/dbus-1/system.d/* "$ROOT/usr/share/dbus-1/system.d/"
		rm -rf "$ROOT/etc/dbus-1"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/COPYING")
end

function test()
	-- The staged programs, the USB helper, the D-Bus policy and service,
	-- and the cupshelpers module.
	sh.run(
		[[
		test -x "$ROOT/usr/bin/system-config-printer"
		test -x "$ROOT/usr/bin/scp-dbus-service"
		test -x "$ROOT/usr/lib/udev/udev-configure-printer"
		readelf -d "$ROOT/usr/lib/udev/udev-configure-printer" | grep -q 'libcups'
		test -f "$ROOT/usr/lib/udev/rules.d/70-printers.rules"
		test -f "$ROOT/usr/lib/systemd/system/configure-printer@.service"
		test -f "$ROOT/usr/share/dbus-1/system.d/com.redhat.NewPrinterNotification.conf"
		test -f "$ROOT/usr/share/dbus-1/services/org.fedoraproject.Config.Printing.service"
		test ! -e "$ROOT/etc/dbus-1"
		test -f "$ROOT/usr/share/system-config-printer/system-config-printer.py"
		sp="$(python -c "import sysconfig; print(sysconfig.get_path('purelib'))")"
		PYTHONPATH="$ROOT$sp" python -c '
import cupshelpers.ppds
assert hasattr(cupshelpers, "getDevices")
'
		# SMB browsing: its module, and pysmbc for it.
		test -f "$ROOT/usr/share/system-config-printer/pysmb.py"
		python -c 'import smbc; smbc.Context()'
	]]
	)
	return true
end
